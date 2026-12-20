BEGIN;
-- Private, bounded binary quarantine. A stored upload is NOT verification evidence.
-- No download, scanner promotion, or browser activation is included in this migration.
CREATE TABLE IF NOT EXISTS atlas_app.company_document_quarantine (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 company_id uuid NOT NULL REFERENCES atlas_app.entity_records(id),
 uploader_auth_user_id text NOT NULL,
 document_type text NOT NULL CHECK (document_type IN ('vergi_levhasi','ticaret_sicil','imza_sirkuleri','faaliyet_belgesi','kalite_belgesi','isg_belgesi','diger')),
 file_format text NOT NULL CHECK (file_format IN ('pdf','png','jpeg','webp')),
 content bytea NOT NULL CHECK (octet_length(content) BETWEEN 1 AND 10485760),
 size_bytes integer GENERATED ALWAYS AS (octet_length(content)) STORED,
 uploaded_at timestamptz NOT NULL DEFAULT now(),
 UNIQUE(company_id,uploader_auth_user_id,document_type)
);
CREATE INDEX IF NOT EXISTS company_document_quarantine_owner_idx
 ON atlas_app.company_document_quarantine(uploader_auth_user_id);
ALTER TABLE atlas_app.company_document_quarantine ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON atlas_app.company_document_quarantine FROM PUBLIC,anonymous,authenticated;

CREATE OR REPLACE FUNCTION atlas_app.quarantine_company_document(
 p_company_id uuid,p_document_type text,p_content_base64 text
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'pg_catalog','atlas_app','pg_temp' AS $function$
DECLARE
 actor text:=nullif(auth.user_id(),'');
 raw_bytes bytea;
 fmt text;
 nbytes integer;
 old_upload atlas_app.company_document_quarantine%ROWTYPE;
 new_id uuid;
 owner_count bigint;
 owner_bytes bigint;
BEGIN
 IF actor IS NULL OR NOT EXISTS (
  SELECT 1 FROM neon_auth."user" u WHERE u.id::text=actor
   AND u."emailVerified" IS TRUE AND coalesce(u.banned,false)=false
 ) THEN RAISE EXCEPTION 'Doğrulanmış hesap gerekli.' USING ERRCODE='42501'; END IF;
 -- Serialize quota checks across the caller's companies.
 PERFORM pg_advisory_xact_lock(hashtextextended(actor,20261204));
 PERFORM 1 FROM atlas_app.entity_records c
 WHERE c.id=p_company_id AND c.entity_type='Company' AND c.owner_auth_user_id=actor
   AND c.is_demo IS FALSE AND c.legacy_source_id IS NULL AND c.status IN ('draft','pending','approved')
 FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Firma bulunamadı veya erişim yetkiniz yok.' USING ERRCODE='42501'; END IF;
 IF p_document_type IS NULL OR p_document_type NOT IN (
  'vergi_levhasi','ticaret_sicil','imza_sirkuleri','faaliyet_belgesi','kalite_belgesi','isg_belgesi','diger'
 ) THEN RAISE EXCEPTION 'Geçersiz belge türü.' USING ERRCODE='22023'; END IF;
 -- Bound the encoded request before decoding, and verify the decoded size again.
 IF p_content_base64 IS NULL OR octet_length(p_content_base64) NOT BETWEEN 4 AND 13981016 THEN
  RAISE EXCEPTION 'Geçersiz dosya boyutu.' USING ERRCODE='22023';
 END IF;
 BEGIN
  raw_bytes:=decode(p_content_base64,'base64');
 EXCEPTION WHEN invalid_parameter_value OR invalid_text_representation THEN
  RAISE EXCEPTION 'Geçersiz dosya kodlaması.' USING ERRCODE='22023';
 END;
 nbytes:=octet_length(raw_bytes);
 IF nbytes NOT BETWEEN 1 AND 10485760 THEN
  RAISE EXCEPTION 'Geçersiz dosya boyutu.' USING ERRCODE='22023';
 END IF;
 -- Signature prefilter only. This is not a malware scan or full format validation.
 fmt:=CASE
  WHEN substring(raw_bytes FROM 1 FOR 5)=decode('255044462d','hex') THEN 'pdf'
  WHEN substring(raw_bytes FROM 1 FOR 8)=decode('89504e470d0a1a0a','hex') THEN 'png'
  WHEN substring(raw_bytes FROM 1 FOR 3)=decode('ffd8ff','hex') THEN 'jpeg'
  WHEN substring(raw_bytes FROM 1 FOR 4)=decode('52494646','hex')
   AND substring(raw_bytes FROM 9 FOR 4)=decode('57454250','hex') THEN 'webp'
  ELSE NULL END;
 IF fmt IS NULL THEN RAISE EXCEPTION 'Desteklenmeyen dosya biçimi.' USING ERRCODE='22023'; END IF;
 SELECT * INTO old_upload FROM atlas_app.company_document_quarantine q
 WHERE q.company_id=p_company_id AND q.uploader_auth_user_id=actor AND q.document_type=p_document_type;
 IF FOUND THEN
  IF old_upload.content=raw_bytes THEN
   RETURN jsonb_build_object('ok',true,'upload_id',old_upload.id,'state','quarantined','size_bytes',nbytes,'changed',false);
  END IF;
  -- Replacement/withdrawal requires a separate audited workflow.
  RAISE EXCEPTION 'Bu tür için karantinada belge var; değiştirme henüz etkin değil.' USING ERRCODE='55000';
 END IF;
 SELECT count(*),coalesce(sum(q.size_bytes),0) INTO owner_count,owner_bytes
 FROM atlas_app.company_document_quarantine q WHERE q.uploader_auth_user_id=actor;
 IF owner_count>=21 OR owner_bytes+nbytes>41943040 THEN
  RAISE EXCEPTION 'Özel belge karantina kotası dolu.' USING ERRCODE='54000';
 END IF;
 INSERT INTO atlas_app.company_document_quarantine(company_id,uploader_auth_user_id,document_type,file_format,content)
 VALUES(p_company_id,actor,p_document_type,fmt,raw_bytes) RETURNING id INTO new_id;
 RETURN jsonb_build_object('ok',true,'upload_id',new_id,'state','quarantined','size_bytes',nbytes,'changed',true);
END $function$;
REVOKE ALL ON FUNCTION atlas_app.quarantine_company_document(uuid,text,text) FROM PUBLIC,anonymous;
GRANT EXECUTE ON FUNCTION atlas_app.quarantine_company_document(uuid,text,text) TO authenticated;
COMMIT;
