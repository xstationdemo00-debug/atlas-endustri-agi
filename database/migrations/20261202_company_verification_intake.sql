BEGIN;
-- Only a future trusted private storage service may register uploaded evidence.
-- Member-facing CRUD and public file URLs must never populate this registry.
CREATE TABLE IF NOT EXISTS atlas_app.company_verification_evidence (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  company_id uuid NOT NULL REFERENCES atlas_app.entity_records(id),
  uploader_auth_user_id text NOT NULL,
  artifact_id uuid NOT NULL UNIQUE,
  document_type text NOT NULL CHECK (document_type IN ('vergi_levhasi','ticaret_sicil','imza_sirkuleri','faaliyet_belgesi','kalite_belgesi','isg_belgesi','diger')),
  state text NOT NULL DEFAULT 'ready' CHECK (state IN ('ready','rejected','withdrawn')),
  registered_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS company_verification_evidence_lookup
 ON atlas_app.company_verification_evidence(company_id,uploader_auth_user_id,document_type) WHERE state='ready';
CREATE TABLE IF NOT EXISTS atlas_app.company_verification_intake (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  company_id uuid NOT NULL REFERENCES atlas_app.entity_records(id),
  requester_auth_user_id text NOT NULL,
  evidence_ids uuid[] NOT NULL CHECK (cardinality(evidence_ids)=3),
  submitted_at timestamptz NOT NULL DEFAULT now(),
  state text NOT NULL DEFAULT 'submitted' CHECK (state IN ('submitted','closed'))
);
CREATE UNIQUE INDEX IF NOT EXISTS company_verification_one_open_intake
 ON atlas_app.company_verification_intake(company_id) WHERE state='submitted';
ALTER TABLE atlas_app.company_verification_evidence ENABLE ROW LEVEL SECURITY;
ALTER TABLE atlas_app.company_verification_intake ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON atlas_app.company_verification_evidence,atlas_app.company_verification_intake FROM PUBLIC,anonymous,authenticated;

CREATE OR REPLACE FUNCTION atlas_app.submit_company_verification(p_company_id uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'pg_catalog','atlas_app','pg_temp' AS $$
DECLARE
 actor text:=nullif(auth.user_id(),'');
 company atlas_app.entity_records%ROWTYPE;
 evidence uuid[];
 missing text[];
 intake_id uuid;
BEGIN
 IF actor IS NULL OR NOT EXISTS (
  SELECT 1 FROM neon_auth."user" u
  WHERE u.id::text=actor AND u."emailVerified" IS TRUE AND coalesce(u.banned,false)=false
 ) THEN RAISE EXCEPTION 'Doğrulanmış hesap gerekli.' USING ERRCODE='42501'; END IF;
 SELECT * INTO company FROM atlas_app.entity_records c
 WHERE c.id=p_company_id AND c.entity_type='Company' AND c.owner_auth_user_id=actor
   AND c.is_demo IS FALSE AND c.legacy_source_id IS NULL AND c.status IN ('draft','pending','approved')
 FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Firma bulunamadı veya erişim yetkiniz yok.' USING ERRCODE='42501'; END IF;
 IF company.payload->>'verification_status'='verified' THEN
  RETURN jsonb_build_object('ok',false,'error','Bu firma zaten doğrulanmış.');
 END IF;
 SELECT i.id INTO intake_id FROM atlas_app.company_verification_intake i
 WHERE i.company_id=company.id AND i.requester_auth_user_id=actor AND i.state='submitted';
 IF FOUND THEN RETURN jsonb_build_object('ok',true,'id',intake_id,'status','in_review','changed',false); END IF;
 IF EXISTS (
  SELECT 1 FROM unnest(ARRAY['name','legal_name','tax_number','city','phone','email']) AS required(field)
  WHERE jsonb_typeof(company.payload->field) IS DISTINCT FROM 'string'
     OR nullif(btrim(company.payload->>field),'') IS NULL
 ) OR jsonb_typeof(company.payload->'capability_tags') IS DISTINCT FROM 'array' THEN
  RETURN jsonb_build_object('ok',false,'error','Firma bilgileri ve üretim kabiliyetleri tamamlanmalı.');
 END IF;
 IF NOT EXISTS (SELECT 1 FROM jsonb_array_elements(company.payload->'capability_tags') AS x(tag)
  WHERE jsonb_typeof(tag)='string' AND nullif(btrim(tag #>> '{}'),'') IS NOT NULL) THEN
  RETURN jsonb_build_object('ok',false,'error','En az bir üretim kabiliyeti gerekli.');
 END IF;
 SELECT array_agg(selected.id ORDER BY req.document_type) FILTER (WHERE selected.id IS NOT NULL),
        array_agg(req.document_type ORDER BY req.document_type) FILTER (WHERE selected.id IS NULL)
 INTO evidence,missing
 FROM unnest(ARRAY['vergi_levhasi','ticaret_sicil','imza_sirkuleri']) AS req(document_type)
 LEFT JOIN LATERAL (
  SELECT d.id FROM atlas_app.company_verification_evidence d
  WHERE d.company_id=company.id AND d.uploader_auth_user_id=actor
    AND d.document_type=req.document_type AND d.state='ready'
  ORDER BY d.registered_at DESC,d.id LIMIT 1 FOR SHARE
 ) selected ON true;
 IF missing IS NOT NULL THEN
  RETURN jsonb_build_object('ok',false,'error','Zorunlu özel belgeler henüz doğrulanamadı.','missing_documents',to_jsonb(missing));
 END IF;
 INSERT INTO atlas_app.company_verification_intake(company_id,requester_auth_user_id,evidence_ids)
 VALUES(company.id,actor,evidence) RETURNING id INTO intake_id;
 UPDATE atlas_app.entity_records SET payload=payload||jsonb_build_object(
  'verification_status','in_review','verification_submitted_at',now()
 ),updated_at=now() WHERE id=company.id;
 RETURN jsonb_build_object('ok',true,'id',intake_id,'status','in_review','changed',true);
END $$;
REVOKE ALL ON FUNCTION atlas_app.submit_company_verification(uuid) FROM PUBLIC,anonymous;
GRANT EXECUTE ON FUNCTION atlas_app.submit_company_verification(uuid) TO authenticated;
COMMIT;
