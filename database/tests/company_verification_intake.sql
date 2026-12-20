\set ON_ERROR_STOP on
\ir ../migrations/20261202_company_verification_intake.sql
\ir ../migrations/20261202_company_verification_queue.sql
\ir ../migrations/20261202_company_verification_status.sql
\ir ../migrations/20261220_company_verification_return.sql
BEGIN;
INSERT INTO neon_auth."user" (id,email,"emailVerified",banned) VALUES
 ('fixture-reviewer','reviewer@example.invalid',true,false),
 ('fixture-banned-reviewer','banned-reviewer@example.invalid',true,true);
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
DO $$ BEGIN
 IF has_function_privilege('anonymous','atlas_app.admin_company_verification_queue(integer)','EXECUTE')
 THEN RAISE EXCEPTION 'Anonymous queue access'; END IF;
END $$;
SET LOCAL ROLE authenticated;
DO $$
DECLARE q jsonb; item jsonb; auth_id text;
BEGIN
 PERFORM set_config('atlas_test.user_id','owner',true);
 PERFORM set_config('atlas_test.member_role','{"role":"member"}',true);
 BEGIN PERFORM atlas_app.admin_company_verification_queue(); RAISE EXCEPTION 'Owner read admin queue'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 PERFORM set_config('atlas_test.member_role','{"role":"admin"}',true);
 FOREACH auth_id IN ARRAY ARRAY['unverified','fixture-banned-reviewer']
 LOOP
  PERFORM set_config('atlas_test.user_id',auth_id,true);
  BEGIN PERFORM atlas_app.admin_company_verification_queue(); RAISE EXCEPTION 'Blocked reviewer read admin queue'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 END LOOP;
 PERFORM set_config('atlas_test.user_id','fixture-reviewer',true);
 BEGIN PERFORM atlas_app.admin_company_verification_queue(101); RAISE EXCEPTION 'Oversized queue listing accepted'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 q:=atlas_app.admin_company_verification_queue();
 item:=q->'items'->0;
 IF q->'ok' IS DISTINCT FROM 'true'::jsonb OR jsonb_array_length(q->'items') IS DISTINCT FROM 1
  OR item->>'company_name' IS DISTINCT FROM 'Fixture'
  OR jsonb_array_length(item->'evidence') IS DISTINCT FROM 3
 THEN RAISE EXCEPTION 'Admin queue result incorrect: %',q; END IF;
 IF item - ARRAY['id','company_id','company_name','city','submitted_at','evidence'] <> '{}'::jsonb
  OR EXISTS (SELECT 1 FROM jsonb_array_elements(item->'evidence') AS d(entry) WHERE entry-ARRAY['type','state'] <> '{}'::jsonb)
 THEN RAISE EXCEPTION 'Private contact, storage or identity fields returned'; END IF;
END $$;
RESET ROLE;

-- An owner's receipt is read-only; no evidence IDs, storage keys or other users' records.
INSERT INTO atlas_app.entity_records(id,entity_type,owner_auth_user_id,status,payload,is_demo,legacy_source_id)
VALUES
 ('70000000-0000-4000-8000-000000000003','Company','owner','draft','{}',true,NULL),
 ('70000000-0000-4000-8000-000000000004','Company','owner','draft','{}',false,'fixture-legacy');
DO $$ BEGIN
 IF has_function_privilege('anonymous','atlas_app.my_company_verification_status(uuid)','EXECUTE')
 THEN RAISE EXCEPTION 'Anonymous verification status access'; END IF;
END $$;
SET LOCAL ROLE authenticated;
DO $$
DECLARE firm uuid:='70000000-0000-4000-8000-000000000001'; r jsonb; bad_id uuid; bad_actor text;
BEGIN
 PERFORM set_config('atlas_test.member_role','{"role":"member"}',true);
 FOREACH bad_actor IN ARRAY ARRAY['unverified','outsider','fixture-banned-reviewer','invitee']
 LOOP
  PERFORM set_config('atlas_test.user_id',bad_actor,true);
  BEGIN PERFORM atlas_app.my_company_verification_status(firm); RAISE EXCEPTION 'Unauthorized status access: %',bad_actor;
  EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 END LOOP;
 PERFORM set_config('atlas_test.user_id','owner',true);
 FOREACH bad_id IN ARRAY ARRAY['70000000-0000-4000-8000-000000000003'::uuid,'70000000-0000-4000-8000-000000000004'::uuid,'70000000-0000-4000-8000-000000000099'::uuid]
 LOOP
  BEGIN PERFORM atlas_app.my_company_verification_status(bad_id); RAISE EXCEPTION 'Demo, legacy or absent record exposed';
  EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 END LOOP;
 r:=atlas_app.my_company_verification_status('70000000-0000-4000-8000-000000000002');
 IF r->>'intake_status' IS DISTINCT FROM 'no_open_intake' OR r->'receipt_id' IS DISTINCT FROM 'null'::jsonb
   OR r->'evidence' IS DISTINCT FROM '[]'::jsonb THEN RAISE EXCEPTION 'No-intake response incorrect: %',r; END IF;
 r:=atlas_app.my_company_verification_status(firm);
 IF r->'ok' IS DISTINCT FROM 'true'::jsonb OR r->>'company_id' IS DISTINCT FROM firm::text
   OR r->>'intake_status' IS DISTINCT FROM 'submitted' OR r->>'receipt_id' IS NULL OR r->>'submitted_at' IS NULL
   OR jsonb_array_length(r->'evidence') IS DISTINCT FROM 3
   OR EXISTS (SELECT 1 FROM jsonb_array_elements(r->'evidence') x(item) WHERE item->>'state' IS DISTINCT FROM 'ready')
 THEN RAISE EXCEPTION 'Owner receipt incorrect: %',r; END IF;
 IF r-ARRAY['ok','company_id','intake_status','receipt_id','submitted_at','evidence'] <> '{}'::jsonb
   OR EXISTS (SELECT 1 FROM jsonb_array_elements(r->'evidence') x(item) WHERE item-ARRAY['type','state'] <> '{}'::jsonb)
 THEN RAISE EXCEPTION 'Private evidence fields exposed'; END IF;
END $$;
DO $$
DECLARE cid uuid:='70000000-0000-4000-8000-000000000001'; rid uuid;
BEGIN
 rid:=(atlas_app.my_company_verification_status(cid)->>'receipt_id')::uuid;
 PERFORM set_config('atlas_test.member_role','{"role":"admin"}',true);
 BEGIN PERFORM atlas_app.return_incomplete_verification(rid,cid,true); RAISE EXCEPTION 'Self review allowed';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 PERFORM set_config('atlas_test.user_id','fixture-reviewer',true);
 BEGIN PERFORM atlas_app.return_incomplete_verification(rid,cid,true); RAISE EXCEPTION 'Complete application returned';
 EXCEPTION WHEN object_not_in_prerequisite_state THEN NULL; END;
 PERFORM set_config('atlas_test.user_id','owner',true);
 PERFORM set_config('atlas_test.member_role','{"role":"member"}',true);
END $$;
RESET ROLE;
UPDATE atlas_app.company_verification_evidence SET state='withdrawn'
WHERE artifact_id='71000000-0000-4000-8000-000000000005';
SET LOCAL ROLE authenticated;
DO $$
DECLARE r jsonb;
BEGIN
 r:=atlas_app.my_company_verification_status('70000000-0000-4000-8000-000000000001');
 IF NOT EXISTS (SELECT 1 FROM jsonb_array_elements(r->'evidence') x(item)
  WHERE item->>'type'='imza_sirkuleri' AND item->>'state'='withdrawn')
 THEN RAISE EXCEPTION 'Withdrawn evidence shown as ready: %',r; END IF;
END $$;
RESET ROLE;
DO $$ BEGIN
 IF (SELECT count(*) FROM atlas_app.company_verification_intake)<>1 OR NOT EXISTS (
 SELECT 1 FROM atlas_app.entity_records WHERE id='70000000-0000-4000-8000-000000000001'
 AND status='draft' AND payload->>'verification_status'='in_review')
 THEN RAISE EXCEPTION 'Read changed verification or public state'; END IF;
END $$;

SET LOCAL ROLE authenticated;
DO $$
DECLARE cid uuid:='70000000-0000-4000-8000-000000000001'; rid uuid; result jsonb;
BEGIN
 rid:=(atlas_app.my_company_verification_status(cid)->>'receipt_id')::uuid;
 PERFORM set_config('atlas_test.user_id','fixture-reviewer',true);
 PERFORM set_config('atlas_test.member_role','{"role":"admin"}',true);
 PERFORM atlas_app.return_incomplete_verification(rid,cid,true);
 PERFORM set_config('atlas_test.user_id','owner',true);
 PERFORM set_config('atlas_test.member_role','{"role":"member"}',true);
 result:=atlas_app.my_company_verification_status(cid);
 IF result->'correction_documents' IS DISTINCT FROM '["imza_sirkuleri"]'::jsonb
 OR result->>'intake_status' IS DISTINCT FROM 'no_open_intake' THEN RAISE EXCEPTION 'Wrong correction'; END IF;
END $$;
RESET ROLE;
INSERT INTO atlas_app.company_verification_evidence(company_id,uploader_auth_user_id,artifact_id,document_type)
VALUES('70000000-0000-4000-8000-000000000001','owner',gen_random_uuid(),'imza_sirkuleri');
SET LOCAL ROLE authenticated;
DO $$ DECLARE result jsonb; BEGIN
 result:=atlas_app.submit_company_verification('70000000-0000-4000-8000-000000000001');
 IF result->'changed' IS DISTINCT FROM 'true'::jsonb THEN RAISE EXCEPTION 'Resubmission failed'; END IF;
END $$;
RESET ROLE;
ROLLBACK;
