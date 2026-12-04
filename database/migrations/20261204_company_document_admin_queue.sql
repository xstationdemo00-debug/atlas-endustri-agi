BEGIN;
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
   'uploaded_at',s.uploaded_at,'state','quarantined'
 ) ORDER BY s.uploaded_at DESC,s.id DESC),'[]'::jsonb) INTO items
 FROM (
  SELECT q.id,q.company_id,left(c.payload->>'name',160) AS company_name,
   q.document_type,q.file_format,q.size_bytes,q.uploaded_at
  FROM atlas_app.company_document_quarantine q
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
