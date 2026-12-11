\set ON_ERROR_STOP on
\ir ../migrations/20261204_company_document_admin_queue.sql
BEGIN;
INSERT INTO neon_auth."user"(id,email,"emailVerified",banned)
 VALUES ('fixture-queue-admin','queue-admin@example.invalid',true,false),
 ('fixture-queue-banned','queue-banned@example.invalid',true,true);
INSERT INTO atlas_app.entity_records(id,entity_type,owner_auth_user_id,status,payload,is_demo,legacy_source_id)
VALUES
 ('75000000-0000-4000-8000-000000000001','Company','owner','draft','{"name":"Fixture","tax_number":"private-fixture"}',false,NULL),
 ('75000000-0000-4000-8000-000000000002','Company','owner','draft','{}',true,NULL),
 ('75000000-0000-4000-8000-000000000003','Company','owner','draft','{}',false,'fixture-old'),
 ('75000000-0000-4000-8000-000000000004','Company','fixture-queue-banned','draft','{}',false,NULL);
INSERT INTO atlas_app.company_document_quarantine(id,company_id,uploader_auth_user_id,document_type,file_format,content,uploaded_at)
VALUES
 ('75100000-0000-4000-8000-000000000001','75000000-0000-4000-8000-000000000001','owner','vergi_levhasi','pdf',decode('255044462d','hex'),'2026-12-04 01:00Z'),
 ('75100000-0000-4000-8000-000000000002','75000000-0000-4000-8000-000000000001','owner','ticaret_sicil','pdf',decode('255044462d','hex'),'2026-12-04 02:00Z'),
 ('75100000-0000-4000-8000-000000000003','75000000-0000-4000-8000-000000000001','owner','imza_sirkuleri','pdf',decode('255044462d','hex'),'2026-12-04 03:00Z'),
 ('75100000-0000-4000-8000-000000000004','75000000-0000-4000-8000-000000000001','outsider','diger','pdf',decode('255044462d','hex'),'2026-12-04 04:00Z'),
 ('75100000-0000-4000-8000-000000000005','75000000-0000-4000-8000-000000000002','owner','diger','pdf',decode('255044462d','hex'),'2026-12-04 04:00Z'),
 ('75100000-0000-4000-8000-000000000006','75000000-0000-4000-8000-000000000003','owner','diger','pdf',decode('255044462d','hex'),'2026-12-04 04:00Z'),
 ('75100000-0000-4000-8000-000000000007','75000000-0000-4000-8000-000000000004','fixture-queue-banned','diger','pdf',decode('255044462d','hex'),'2026-12-04 04:00Z');
INSERT INTO atlas_app.company_verification_evidence(company_id,uploader_auth_user_id,artifact_id,document_type)
 VALUES ('75000000-0000-4000-8000-000000000001','owner','75100000-0000-4000-8000-000000000003','imza_sirkuleri');
DO $test$ BEGIN
 IF has_function_privilege('anonymous','atlas_app.admin_company_document_quarantine(integer)','EXECUTE')
 THEN RAISE EXCEPTION 'Anonymous queue access'; END IF;
END $test$;
SET LOCAL ROLE authenticated;
DO $test$
DECLARE r jsonb; actor text;
BEGIN
 PERFORM set_config('atlas_test.user_id','owner',true);
 PERFORM set_config('atlas_test.member_role','{"role":"member"}',true);
 BEGIN PERFORM atlas_app.admin_company_document_quarantine(); RAISE EXCEPTION 'Member read admin queue';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 PERFORM set_config('atlas_test.member_role','{"role":"admin"}',true);
 FOREACH actor IN ARRAY ARRAY['unverified','fixture-queue-banned']
 LOOP
  PERFORM set_config('atlas_test.user_id',actor,true);
  BEGIN PERFORM atlas_app.admin_company_document_quarantine(); RAISE EXCEPTION 'Blocked admin read queue';
  EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 END LOOP;
 PERFORM set_config('atlas_test.user_id','fixture-queue-admin',true);
 BEGIN PERFORM atlas_app.admin_company_document_quarantine(101); RAISE EXCEPTION 'Oversized queue';
 EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 r:=atlas_app.admin_company_document_quarantine(1);
 IF jsonb_array_length(r->'items') IS DISTINCT FROM 1 OR r->'items'->0->>'upload_id' IS DISTINCT FROM '75100000-0000-4000-8000-000000000002'
 THEN RAISE EXCEPTION 'Queue limit/order invalid'; END IF;
 r:=atlas_app.admin_company_document_quarantine();
 IF r->'ok' IS DISTINCT FROM 'true'::jsonb OR jsonb_array_length(r->'items') IS DISTINCT FROM 2
 OR r-ARRAY['ok','items'] <> '{}'::jsonb
 OR EXISTS(SELECT 1 FROM jsonb_array_elements(r->'items') x(item)
  WHERE item-ARRAY['upload_id','company_id','company_name','type','format','size_bytes','uploaded_at','state'] <> '{}'::jsonb
   OR item->>'company_name' IS DISTINCT FROM 'Fixture' OR item->>'state' IS DISTINCT FROM 'quarantined'
   OR (item->>'size_bytes')::integer IS DISTINCT FROM 5)
 THEN RAISE EXCEPTION 'Unsafe queue projection or filters'; END IF;
END $test$;
RESET ROLE;
DO $test$ BEGIN
 IF (SELECT count(*) FROM atlas_app.company_document_quarantine)<>7
 OR (SELECT count(*) FROM atlas_app.company_verification_evidence WHERE company_id='75000000-0000-4000-8000-000000000001')<>1
 OR EXISTS(SELECT 1 FROM atlas_app.company_verification_intake WHERE company_id='75000000-0000-4000-8000-000000000001')
 THEN RAISE EXCEPTION 'Read changed state'; END IF;
END $test$;
ROLLBACK;
