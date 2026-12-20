BEGIN;
-- A correction closes one intake, never approves a company or changes evidence.
CREATE TABLE IF NOT EXISTS atlas_app.company_verification_returns (
 intake_id uuid PRIMARY KEY REFERENCES atlas_app.company_verification_intake(id),
 reviewer_id text NOT NULL,
 missing_types text[] NOT NULL CHECK (cardinality(missing_types) BETWEEN 1 AND 3),
 returned_at timestamptz NOT NULL DEFAULT clock_timestamp()
);
ALTER TABLE atlas_app.company_verification_returns ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON atlas_app.company_verification_returns FROM PUBLIC, anonymous, authenticated;

CREATE OR REPLACE FUNCTION atlas_app.return_incomplete_verification(p_id uuid,p_company_id uuid,p_confirm boolean)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'pg_catalog','atlas_app','pg_temp' AS $body$
DECLARE actor text:=nullif(auth.user_id(),'');
 c atlas_app.entity_records%ROWTYPE;
 i atlas_app.company_verification_intake%ROWTYPE;
 missing text[];
BEGIN
 IF actor IS NULL OR NOT EXISTS (SELECT 1 FROM neon_auth."user" u WHERE u.id::text=actor
  AND u."emailVerified" IS TRUE AND coalesce(u.banned,false)=false)
  OR atlas_app.current_member_role()->>'role' IS DISTINCT FROM 'admin'
 THEN RAISE EXCEPTION 'Yönetici gerekli.' USING ERRCODE='42501'; END IF;
 IF p_confirm IS DISTINCT FROM true THEN RAISE EXCEPTION 'Onay gerekli.' USING ERRCODE='22023'; END IF;
 SELECT * INTO c FROM atlas_app.entity_records WHERE id=p_company_id AND entity_type='Company'
  AND owner_auth_user_id IS NOT NULL AND owner_auth_user_id<>actor AND is_demo IS FALSE
  AND legacy_source_id IS NULL AND status IN ('draft','pending','approved') FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Firma erişimi reddedildi.' USING ERRCODE='42501'; END IF;
 SELECT * INTO i FROM atlas_app.company_verification_intake WHERE id=p_id AND company_id=c.id
  AND requester_auth_user_id=c.owner_auth_user_id AND state='submitted' FOR UPDATE;
 IF NOT FOUND OR c.payload->>'verification_status' IS DISTINCT FROM 'in_review'
 THEN RAISE EXCEPTION 'Başvuru değişmiş.' USING ERRCODE='40001'; END IF;
 PERFORM 1 FROM atlas_app.company_verification_evidence WHERE id=ANY(i.evidence_ids)
  ORDER BY id FOR SHARE;
 SELECT array_agg(req.t ORDER BY req.t) INTO missing
 FROM unnest(ARRAY['vergi_levhasi','ticaret_sicil','imza_sirkuleri']) req(t)
 WHERE NOT EXISTS (SELECT 1 FROM atlas_app.company_verification_evidence d
  WHERE d.id=ANY(i.evidence_ids) AND d.company_id=c.id AND d.uploader_auth_user_id=i.requester_auth_user_id
   AND d.document_type=req.t AND d.state='ready');
 IF missing IS NULL THEN RAISE EXCEPTION 'Eksik belge bulunmadı.' USING ERRCODE='55000'; END IF;
 INSERT INTO atlas_app.company_verification_returns(intake_id,reviewer_id,missing_types)
 VALUES(i.id,actor,missing);
 UPDATE atlas_app.company_verification_intake SET state='closed' WHERE id=i.id;
 UPDATE atlas_app.entity_records SET payload=(payload-'verification_submitted_at')||
  jsonb_build_object('verification_status','pending'),updated_at=clock_timestamp() WHERE id=c.id;
 RETURN jsonb_build_object('ok',true,'id',i.id,'company_id',c.id,'state','returned');
END $body$;
REVOKE ALL ON FUNCTION atlas_app.return_incomplete_verification(uuid,uuid,boolean) FROM PUBLIC,anonymous;
GRANT EXECUTE ON FUNCTION atlas_app.return_incomplete_verification(uuid,uuid,boolean) TO authenticated;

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
  SELECT to_jsonb(r.missing_types) INTO evidence
  FROM atlas_app.company_verification_returns r
  JOIN atlas_app.company_verification_intake i ON i.id=r.intake_id
  WHERE i.company_id=p_company_id AND i.requester_auth_user_id=actor AND i.state='closed'
   AND NOT EXISTS (SELECT 1 FROM atlas_app.company_verification_intake newer
    WHERE newer.company_id=i.company_id AND newer.submitted_at>i.submitted_at)
  ORDER BY r.returned_at DESC LIMIT 1;
  RETURN jsonb_strip_nulls(jsonb_build_object('ok',true,'company_id',p_company_id,'intake_status','no_open_intake',
    'correction_documents',evidence,
    'evidence','[]'::jsonb)) || jsonb_build_object('receipt_id',NULL,'submitted_at',NULL);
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
