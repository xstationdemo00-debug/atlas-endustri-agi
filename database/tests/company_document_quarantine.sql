\set ON_ERROR_STOP on
\ir ../migrations/20261204_company_document_quarantine.sql
BEGIN;
-- Header-only synthetic bytes test storage and authorization; not real documents.
INSERT INTO neon_auth."user"(id,email,"emailVerified",banned)
 VALUES ('fixture-quarantine-banned','quarantine-banned@example.invalid',true,true);
INSERT INTO atlas_app.entity_records(id,entity_type,owner_auth_user_id,status,payload,is_demo,legacy_source_id)
VALUES
 ('73000000-0000-4000-8000-000000000001','Company','owner','draft','{}',false,NULL),
 ('73000000-0000-4000-8000-000000000002','Company','owner','draft','{}',true,NULL),
 ('73000000-0000-4000-8000-000000000003','Company','owner','draft','{}',false,'fixture-old');
DO $test$ BEGIN
 IF has_function_privilege('anonymous','atlas_app.quarantine_company_document(uuid,text,text)','EXECUTE')
 OR has_table_privilege('authenticated','atlas_app.company_document_quarantine','SELECT')
 OR has_table_privilege('authenticated','atlas_app.company_document_quarantine','INSERT')
 OR has_table_privilege('authenticated','atlas_app.company_document_quarantine','UPDATE')
 OR has_table_privilege('authenticated','atlas_app.company_document_quarantine','DELETE')
 OR has_table_privilege('anonymous','atlas_app.company_document_quarantine','SELECT')
 THEN RAISE EXCEPTION 'Private binary grants unsafe'; END IF;
END $test$;
SET LOCAL ROLE authenticated;
DO $test$
DECLARE firm uuid:='73000000-0000-4000-8000-000000000001';
 pdf text:=encode(decode('255044462d66697874757265','hex'),'base64');
 r jsonb; receipt text; bad_actor text; bad_company uuid;
BEGIN
 FOREACH bad_actor IN ARRAY ARRAY['unverified','outsider','fixture-quarantine-banned','invitee']
 LOOP
  PERFORM set_config('atlas_test.user_id',bad_actor,true);
  BEGIN PERFORM atlas_app.quarantine_company_document(firm,'vergi_levhasi',pdf);
   RAISE EXCEPTION 'Unauthorized upload';
  EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 END LOOP;
 PERFORM set_config('atlas_test.user_id','owner',true);
 FOREACH bad_company IN ARRAY ARRAY['73000000-0000-4000-8000-000000000002'::uuid,'73000000-0000-4000-8000-000000000003'::uuid]
 LOOP
  BEGIN PERFORM atlas_app.quarantine_company_document(bad_company,'vergi_levhasi',pdf);
   RAISE EXCEPTION 'Demo/legacy upload accepted';
  EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 END LOOP;
 BEGIN PERFORM atlas_app.quarantine_company_document(firm,'invalid',pdf);
  RAISE EXCEPTION 'Invalid document type accepted';
 EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 BEGIN PERFORM atlas_app.quarantine_company_document(firm,'vergi_levhasi','!!!!');
  RAISE EXCEPTION 'Invalid encoding accepted';
 EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 BEGIN PERFORM atlas_app.quarantine_company_document(firm,'vergi_levhasi','dGVzdA==');
  RAISE EXCEPTION 'Unsupported signature accepted';
 EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 BEGIN PERFORM atlas_app.quarantine_company_document(firm,'vergi_levhasi',repeat('A',13981020));
  RAISE EXCEPTION 'Oversized input accepted';
 EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 r:=atlas_app.quarantine_company_document(firm,'vergi_levhasi',pdf);
 receipt:=r->>'upload_id';
 IF r->'ok' IS DISTINCT FROM 'true'::jsonb OR receipt IS NULL
 OR r->>'state' IS DISTINCT FROM 'quarantined' OR r->'changed' IS DISTINCT FROM 'true'::jsonb
 OR (r->>'size_bytes')::integer IS DISTINCT FROM 12
 OR r-ARRAY['ok','upload_id','state','size_bytes','changed'] <> '{}'::jsonb
 THEN RAISE EXCEPTION 'Invalid upload receipt'; END IF;
 r:=atlas_app.quarantine_company_document(firm,'vergi_levhasi',pdf);
 IF r->>'upload_id' IS DISTINCT FROM receipt OR r->'changed' IS DISTINCT FROM 'false'::jsonb
 THEN RAISE EXCEPTION 'Retry not idempotent'; END IF;
 BEGIN PERFORM atlas_app.quarantine_company_document(firm,'vergi_levhasi',encode(decode('255044462d616263','hex'),'base64'));
  RAISE EXCEPTION 'Existing quarantine silently overwritten';
 EXCEPTION WHEN object_not_in_prerequisite_state THEN NULL; END;
 r:=atlas_app.quarantine_company_document(firm,'ticaret_sicil',encode(decode('89504e470d0a1a0a','hex'),'base64'));
 IF r->>'state' IS DISTINCT FROM 'quarantined' THEN RAISE EXCEPTION 'PNG quarantine failed'; END IF;
 r:=atlas_app.quarantine_company_document(firm,'imza_sirkuleri',encode(decode('ffd8ff00','hex'),'base64'));
 IF r->>'state' IS DISTINCT FROM 'quarantined' THEN RAISE EXCEPTION 'JPEG quarantine failed'; END IF;
 r:=atlas_app.quarantine_company_document(firm,'diger',encode(decode('524946460000000057454250','hex'),'base64'));
 IF r->>'state' IS DISTINCT FROM 'quarantined' THEN RAISE EXCEPTION 'WEBP quarantine failed'; END IF;
END $test$;
RESET ROLE;
DO $test$ BEGIN
 IF (SELECT count(*) FROM atlas_app.company_document_quarantine)<>4
 OR NOT EXISTS(SELECT 1 FROM atlas_app.company_document_quarantine WHERE document_type='vergi_levhasi' AND file_format='pdf'
   AND content=decode('255044462d66697874757265','hex') AND size_bytes=12)
 OR EXISTS(SELECT 1 FROM atlas_app.company_verification_evidence WHERE company_id='73000000-0000-4000-8000-000000000001')
 OR EXISTS(SELECT 1 FROM atlas_app.company_verification_intake WHERE company_id='73000000-0000-4000-8000-000000000001')
 OR NOT EXISTS(SELECT 1 FROM atlas_app.entity_records WHERE id='73000000-0000-4000-8000-000000000001' AND status='draft' AND payload='{}'::jsonb)
 THEN RAISE EXCEPTION 'Quarantine bytes, isolation or state incorrect'; END IF;
END $test$;
-- Seed additional disposable rows to exercise the per-owner count limit.
WITH companies AS (
 INSERT INTO atlas_app.entity_records(id,entity_type,owner_auth_user_id,status,payload)
 SELECT gen_random_uuid(),'Company','owner','draft','{}'::jsonb FROM generate_series(1,17)
 RETURNING id
)
INSERT INTO atlas_app.company_document_quarantine(company_id,uploader_auth_user_id,document_type,file_format,content)
 SELECT id,'owner','diger','pdf',decode('255044462d','hex') FROM companies;
SET LOCAL ROLE authenticated;
DO $test$ BEGIN
 PERFORM set_config('atlas_test.user_id','owner',true);
 BEGIN PERFORM atlas_app.quarantine_company_document('73000000-0000-4000-8000-000000000001','faaliyet_belgesi','JVBERi0=');
  RAISE EXCEPTION 'Owner count quota exceeded';
 EXCEPTION WHEN program_limit_exceeded THEN NULL; END;
END $test$;
RESET ROLE;
ROLLBACK;
