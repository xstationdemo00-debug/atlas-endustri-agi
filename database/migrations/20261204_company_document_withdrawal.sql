BEGIN;
-- Only unpromoted quarantined uploads can be withdrawn. No content is retained
-- in the withdrawal receipt, and old receipts cannot delete a replacement.
CREATE TABLE IF NOT EXISTS atlas_app.company_document_withdrawals (
 upload_id uuid PRIMARY KEY,
 company_id uuid NOT NULL,
 uploader_auth_user_id text NOT NULL,
 document_type text NOT NULL,
 withdrawn_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE atlas_app.company_document_withdrawals ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON atlas_app.company_document_withdrawals FROM PUBLIC,anonymous,authenticated;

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
   'size_bytes',q.size_bytes,'uploaded_at',q.uploaded_at,'state','quarantined'
 ) ORDER BY q.document_type),'[]'::jsonb) INTO items
 FROM atlas_app.company_document_quarantine q
 WHERE q.company_id=p_company_id AND q.uploader_auth_user_id=actor;
 RETURN jsonb_build_object('ok',true,'company_id',p_company_id,'items',items);
END $function$;

CREATE OR REPLACE FUNCTION atlas_app.withdraw_company_document_quarantine(p_company_id uuid,p_upload_id uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'pg_catalog','atlas_app','pg_temp' AS $function$
DECLARE actor text:=nullif(auth.user_id(),''); upload_type text;
BEGIN
 IF actor IS NULL OR NOT EXISTS (
  SELECT 1 FROM neon_auth."user" u WHERE u.id::text=actor
    AND u."emailVerified" IS TRUE AND coalesce(u.banned,false)=false
 ) THEN RAISE EXCEPTION 'Doğrulanmış hesap gerekli.' USING ERRCODE='42501'; END IF;
 -- Same lock order as upload; future trusted promotion must use these locks too.
 PERFORM pg_advisory_xact_lock(hashtextextended(actor,20261204));
 PERFORM 1 FROM atlas_app.entity_records c WHERE c.id=p_company_id AND c.entity_type='Company'
   AND c.owner_auth_user_id=actor AND c.is_demo IS FALSE AND c.legacy_source_id IS NULL
   AND c.status IN ('draft','pending','approved') FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Firma bulunamadı veya erişim yetkiniz yok.' USING ERRCODE='42501'; END IF;
 SELECT q.document_type INTO upload_type FROM atlas_app.company_document_quarantine q
 WHERE q.id=p_upload_id AND q.company_id=p_company_id AND q.uploader_auth_user_id=actor FOR UPDATE;
 IF NOT FOUND THEN
  IF EXISTS(SELECT 1 FROM atlas_app.company_document_withdrawals w
   WHERE w.upload_id=p_upload_id AND w.company_id=p_company_id AND w.uploader_auth_user_id=actor) THEN
   RETURN jsonb_build_object('ok',true,'upload_id',p_upload_id,'state','withdrawn','changed',false);
  END IF;
  RAISE EXCEPTION 'Belge bulunamadı veya erişim yetkiniz yok.' USING ERRCODE='42501';
 END IF;
 IF EXISTS(SELECT 1 FROM atlas_app.company_verification_evidence e WHERE e.artifact_id=p_upload_id) THEN
  RAISE EXCEPTION 'Kanıt kaydı bulunan belge bu işlemle geri çekilemez.' USING ERRCODE='55000';
 END IF;
 INSERT INTO atlas_app.company_document_withdrawals(upload_id,company_id,uploader_auth_user_id,document_type)
 VALUES(p_upload_id,p_company_id,actor,upload_type);
 DELETE FROM atlas_app.company_document_quarantine WHERE id=p_upload_id;
 RETURN jsonb_build_object('ok',true,'upload_id',p_upload_id,'state','withdrawn','changed',true);
END $function$;
REVOKE ALL ON FUNCTION atlas_app.my_company_document_quarantine(uuid),atlas_app.withdraw_company_document_quarantine(uuid,uuid) FROM PUBLIC,anonymous;
GRANT EXECUTE ON FUNCTION atlas_app.my_company_document_quarantine(uuid),atlas_app.withdraw_company_document_quarantine(uuid,uuid) TO authenticated;
COMMIT;
