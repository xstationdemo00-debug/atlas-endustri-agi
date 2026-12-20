BEGIN;
-- Only a dedicated, isolated worker may execute the two scan functions.
-- No browser role can fetch file bytes or record a verdict.
CREATE TABLE IF NOT EXISTS atlas_app.document_scans(
 upload_id uuid PRIMARY KEY REFERENCES atlas_app.company_document_quarantine(id) ON DELETE CASCADE,
 verdict text NOT NULL CHECK(verdict IN ('clear','blocked','error')),
 digest bytea NOT NULL CHECK(octet_length(digest)=32),
 checked_at timestamptz NOT NULL DEFAULT clock_timestamp()
);
ALTER TABLE atlas_app.document_scans ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON atlas_app.document_scans FROM PUBLIC,anonymous,authenticated;

CREATE OR REPLACE FUNCTION atlas_app.next_document_scan()
RETURNS TABLE(upload_id uuid, file_bytes bytea) LANGUAGE sql SECURITY DEFINER
SET search_path TO 'pg_catalog','atlas_app','pg_temp' AS $scan$
 SELECT q.id,q.content FROM atlas_app.company_document_quarantine q
 JOIN atlas_app.entity_records c ON c.id=q.company_id AND c.entity_type='Company'
  AND c.owner_auth_user_id=q.uploader_auth_user_id AND c.is_demo IS FALSE
  AND c.legacy_source_id IS NULL AND c.status IN ('draft','pending','approved')
 JOIN neon_auth."user" u ON u.id::text=q.uploader_auth_user_id
  AND u."emailVerified" IS TRUE AND coalesce(u.banned,false)=false
 LEFT JOIN atlas_app.document_scans s ON s.upload_id=q.id
 WHERE (s.upload_id IS NULL OR (s.verdict='error' AND s.checked_at<now()-interval '15 minutes'))
  AND NOT EXISTS (SELECT 1 FROM atlas_app.company_verification_evidence e WHERE e.artifact_id=q.id)
 ORDER BY q.uploaded_at,q.id LIMIT 1 FOR UPDATE OF q SKIP LOCKED
$scan$;
CREATE OR REPLACE FUNCTION atlas_app.finish_document_scan(p_id uuid,p_digest bytea,p_verdict text)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'pg_catalog','atlas_app','pg_temp' AS $scan$
BEGIN
 IF p_verdict IS NULL OR p_verdict NOT IN ('clear','blocked','error') THEN
  RAISE EXCEPTION 'Invalid scan result' USING ERRCODE='22023'; END IF;
 PERFORM 1 FROM atlas_app.company_document_quarantine q
 WHERE q.id=p_id AND sha256(q.content)=p_digest
 AND NOT EXISTS(SELECT 1 FROM atlas_app.company_verification_evidence e WHERE e.artifact_id=q.id)
 FOR UPDATE;
 IF NOT FOUND THEN RETURN false; END IF;
 INSERT INTO atlas_app.document_scans AS prior(upload_id,verdict,digest)
 VALUES(p_id,p_verdict,p_digest) ON CONFLICT(upload_id) DO UPDATE
 SET verdict=excluded.verdict,checked_at=clock_timestamp(),digest=excluded.digest
 WHERE prior.verdict='error';
 RETURN FOUND;
END $scan$;
REVOKE ALL ON FUNCTION atlas_app.next_document_scan(),atlas_app.finish_document_scan(uuid,bytea,text)
 FROM PUBLIC,anonymous,authenticated;

CREATE OR REPLACE FUNCTION atlas_app.my_company_document_quarantine(p_company_id uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER
SET search_path TO 'pg_catalog','atlas_app','pg_temp' AS $function$
DECLARE actor text:=nullif(auth.user_id(),''); items jsonb;
BEGIN
 IF actor IS NULL OR NOT EXISTS (
  SELECT 1 FROM neon_auth."user" u WHERE u.id::text=actor
    AND u."emailVerified" IS TRUE AND coalesce(u.banned,false)=false
 ) THEN RAISE EXCEPTION 'Doğrulanmış hesap gerekli.' USING ERRCODE='42501'; END IF;
 IF NOT EXISTS (
  SELECT 1 FROM atlas_app.entity_records c WHERE c.id=p_company_id AND c.entity_type='Company'
   AND c.owner_auth_user_id=actor AND c.is_demo IS FALSE AND c.legacy_source_id IS NULL
   AND c.status IN ('draft','pending','approved')
 ) THEN RAISE EXCEPTION 'Firma bulunamadı veya erişim yetkiniz yok.' USING ERRCODE='42501'; END IF;
 SELECT coalesce(jsonb_agg(jsonb_build_object(
   'upload_id',q.id,'type',q.document_type,'format',q.file_format,
   'size_bytes',q.size_bytes,'uploaded_at',q.uploaded_at,'state','quarantined','scan_state',coalesce(s.verdict,'pending')
 ) ORDER BY q.document_type),'[]'::jsonb) INTO items
 FROM atlas_app.company_document_quarantine q
 LEFT JOIN atlas_app.document_scans s ON s.upload_id=q.id
 WHERE q.company_id=p_company_id AND q.uploader_auth_user_id=actor;
 RETURN jsonb_build_object('ok',true,'company_id',p_company_id,'items',items);
END $function$;

REVOKE ALL ON FUNCTION atlas_app.my_company_document_quarantine(uuid) FROM PUBLIC,anonymous;
GRANT EXECUTE ON FUNCTION atlas_app.my_company_document_quarantine(uuid) TO authenticated;

-- Admins can inspect the pending workload, not quarantined bytes or owner identities.
CREATE OR REPLACE FUNCTION atlas_app.admin_company_document_quarantine(p_limit integer DEFAULT 50)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER
SET search_path TO 'pg_catalog','atlas_app','pg_temp' AS $function$
DECLARE actor text:=nullif(auth.user_id(),''); items jsonb;
BEGIN
 IF actor IS NULL OR NOT EXISTS (
   SELECT 1 FROM neon_auth."user" u WHERE u.id::text=actor
    AND u."emailVerified" IS TRUE AND coalesce(u.banned,false)=false
 ) OR atlas_app.current_member_role()->>'role' IS DISTINCT FROM 'admin'
 THEN RAISE EXCEPTION 'Yönetici yetkisi gerekli.' USING ERRCODE='42501'; END IF;
 IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100
 THEN RAISE EXCEPTION 'Geçersiz liste sınırı.' USING ERRCODE='22023'; END IF;
 SELECT coalesce(jsonb_agg(jsonb_build_object(
   'upload_id',s.id,'company_id',s.company_id,'company_name',s.company_name,
   'type',s.document_type,'format',s.file_format,'size_bytes',s.size_bytes,
   'uploaded_at',s.uploaded_at,'state','quarantined','scan_state',s.scan_state
 ) ORDER BY s.uploaded_at DESC,s.id DESC),'[]'::jsonb) INTO items
 FROM (
  SELECT q.id,q.company_id,left(c.payload->>'name',160) AS company_name,
   q.document_type,q.file_format,q.size_bytes,q.uploaded_at,coalesce(scan.verdict,'pending') AS scan_state
  FROM atlas_app.company_document_quarantine q
  LEFT JOIN atlas_app.document_scans scan ON scan.upload_id=q.id
  JOIN atlas_app.entity_records c ON c.id=q.company_id AND c.entity_type='Company'
   AND c.owner_auth_user_id=q.uploader_auth_user_id AND c.is_demo IS FALSE
   AND c.legacy_source_id IS NULL AND c.status IN ('draft','pending','approved')
  WHERE EXISTS (
   SELECT 1 FROM neon_auth."user" u WHERE u.id::text=q.uploader_auth_user_id
    AND u."emailVerified" IS TRUE AND coalesce(u.banned,false)=false
  ) AND NOT EXISTS (
   SELECT 1 FROM atlas_app.company_verification_evidence e WHERE e.artifact_id=q.id
  )
  ORDER BY q.uploaded_at DESC,q.id DESC LIMIT p_limit
 ) s;
 RETURN jsonb_build_object('ok',true,'items',items);
END $function$;
REVOKE ALL ON FUNCTION atlas_app.admin_company_document_quarantine(integer) FROM PUBLIC,anonymous;
GRANT EXECUTE ON FUNCTION atlas_app.admin_company_document_quarantine(integer) TO authenticated;
COMMIT;
