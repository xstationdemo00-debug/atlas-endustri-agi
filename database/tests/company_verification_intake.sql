\set ON_ERROR_STOP on
\ir ../migrations/20261202_company_verification_intake.sql
BEGIN;
INSERT INTO atlas_app.entity_records(id,entity_type,owner_auth_user_id,status,payload)
VALUES
 ('70000000-0000-4000-8000-000000000001','Company','owner','draft',
  '{"name":"Fixture","legal_name":"Fixture A.Ş.","tax_number":"FIXTURE","city":"Ankara","phone":"FIXTURE","email":"fixture@example.invalid","capability_tags":["welding"],"verification_status":"pending"}'),
 ('70000000-0000-4000-8000-000000000002','Company','owner','draft','{"name":"Incomplete"}');
INSERT INTO atlas_app.company_verification_evidence(company_id,uploader_auth_user_id,artifact_id,document_type,state)
VALUES
 ('70000000-0000-4000-8000-000000000001','owner','71000000-0000-4000-8000-000000000001','vergi_levhasi','ready'),
 ('70000000-0000-4000-8000-000000000001','owner','71000000-0000-4000-8000-000000000002','ticaret_sicil','ready'),
 ('70000000-0000-4000-8000-000000000001','outsider','71000000-0000-4000-8000-000000000003','imza_sirkuleri','ready'),
 ('70000000-0000-4000-8000-000000000001','owner','71000000-0000-4000-8000-000000000004','imza_sirkuleri','rejected');
DO $$ BEGIN
 IF has_function_privilege('anonymous','atlas_app.submit_company_verification(uuid)','EXECUTE')
 OR has_table_privilege('authenticated','atlas_app.company_verification_evidence','INSERT')
 OR has_table_privilege('authenticated','atlas_app.company_verification_evidence','SELECT')
 OR has_table_privilege('authenticated','atlas_app.company_verification_intake','SELECT')
 THEN RAISE EXCEPTION 'Private intake grants unsafe'; END IF;
END $$;
SET LOCAL ROLE authenticated;
DO $$
DECLARE company uuid:='70000000-0000-4000-8000-000000000001'; r jsonb;
BEGIN
 PERFORM set_config('atlas_test.user_id','unverified',true);
 BEGIN PERFORM atlas_app.submit_company_verification(company); RAISE EXCEPTION 'Unverified submitted'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 PERFORM set_config('atlas_test.user_id','outsider',true);
 BEGIN PERFORM atlas_app.submit_company_verification(company); RAISE EXCEPTION 'Nonowner submitted'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 PERFORM set_config('atlas_test.user_id','owner',true);
 r:=atlas_app.submit_company_verification('70000000-0000-4000-8000-000000000002');
 IF r->'ok' IS DISTINCT FROM 'false'::jsonb THEN RAISE EXCEPTION 'Incomplete profile accepted'; END IF;
 r:=atlas_app.submit_company_verification(company);
 IF r->'ok' IS DISTINCT FROM 'false'::jsonb OR r->'missing_documents' IS DISTINCT FROM '["imza_sirkuleri"]'::jsonb
 THEN RAISE EXCEPTION 'Rejected or other-user evidence accepted: %',r; END IF;
END $$;
RESET ROLE;
INSERT INTO atlas_app.company_verification_evidence(company_id,uploader_auth_user_id,artifact_id,document_type)
VALUES ('70000000-0000-4000-8000-000000000001','owner','71000000-0000-4000-8000-000000000005','imza_sirkuleri');
SET LOCAL ROLE authenticated;
DO $$
DECLARE company uuid:='70000000-0000-4000-8000-000000000001'; r jsonb; receipt text;
BEGIN
 r:=atlas_app.submit_company_verification(company);
 receipt:=r->>'id';
 IF receipt IS NULL OR r->>'status' IS DISTINCT FROM 'in_review' OR r->'changed' IS DISTINCT FROM 'true'::jsonb
 THEN RAISE EXCEPTION 'Expected intake did not succeed: %',r; END IF;
 r:=atlas_app.submit_company_verification(company);
 IF r->>'id' IS DISTINCT FROM receipt OR r->'changed' IS DISTINCT FROM 'false'::jsonb
 THEN RAISE EXCEPTION 'Repeat created a second receipt: %',r; END IF;
END $$;
RESET ROLE;
DO $$ BEGIN
 IF (SELECT count(*) FROM atlas_app.company_verification_intake)<>1 OR NOT EXISTS (
  SELECT 1 FROM atlas_app.entity_records WHERE id='70000000-0000-4000-8000-000000000001'
   AND status='draft' AND payload->>'verification_status'='in_review'
 ) THEN RAISE EXCEPTION 'Unexpected review record or public status'; END IF;
END $$;
ROLLBACK;
