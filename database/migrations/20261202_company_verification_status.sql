BEGIN;
-- Read only the caller's active verification intake, never document contents or storage identifiers.
CREATE OR REPLACE FUNCTION atlas_app.my_company_verification_status(p_company_id uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER
SET search_path TO 'pg_catalog','atlas_app','pg_temp' AS $$
DECLARE
 actor text:=nullif(auth.user_id(),'');
 intake atlas_app.company_verification_intake%ROWTYPE;
 evidence jsonb;
BEGIN
 IF actor IS NULL OR NOT EXISTS (
  SELECT 1 FROM neon_auth."user" u
  WHERE u.id::text=actor AND u."emailVerified" IS TRUE AND coalesce(u.banned,false)=false
 ) THEN RAISE EXCEPTION 'Doğrulanmış hesap gerekli.' USING ERRCODE='42501'; END IF;
 IF NOT EXISTS (
  SELECT 1 FROM atlas_app.entity_records c
  WHERE c.id=p_company_id AND c.entity_type='Company' AND c.owner_auth_user_id=actor
    AND c.is_demo IS FALSE AND c.legacy_source_id IS NULL AND c.status IN ('draft','pending','approved')
 ) THEN RAISE EXCEPTION 'Firma bulunamadı veya erişim yetkiniz yok.' USING ERRCODE='42501'; END IF;
 SELECT * INTO intake FROM atlas_app.company_verification_intake i
 WHERE i.company_id=p_company_id AND i.requester_auth_user_id=actor AND i.state='submitted';
 IF NOT FOUND THEN
  RETURN jsonb_build_object('ok',true,'company_id',p_company_id,'intake_status','no_open_intake',
    'receipt_id',NULL,'submitted_at',NULL,'evidence','[]'::jsonb);
 END IF;
 SELECT jsonb_agg(jsonb_build_object('type',req.document_type,'state',coalesce(d.state,'missing'))
                  ORDER BY req.document_type) INTO evidence
 FROM unnest(ARRAY['vergi_levhasi','ticaret_sicil','imza_sirkuleri']) AS req(document_type)
 LEFT JOIN LATERAL (
  SELECT e.state FROM atlas_app.company_verification_evidence e
  WHERE e.id=ANY(intake.evidence_ids) AND e.company_id=p_company_id
    AND e.uploader_auth_user_id=actor AND e.document_type=req.document_type
  ORDER BY e.id LIMIT 1
 ) d ON true;
 RETURN jsonb_build_object('ok',true,'company_id',p_company_id,'intake_status','submitted',
   'receipt_id',intake.id,'submitted_at',intake.submitted_at,'evidence',evidence);
END $$;
REVOKE ALL ON FUNCTION atlas_app.my_company_verification_status(uuid) FROM PUBLIC,anonymous;
GRANT EXECUTE ON FUNCTION atlas_app.my_company_verification_status(uuid) TO authenticated;
COMMIT;
