\set ON_ERROR_STOP on
\ir ../migrations/20261204_company_document_withdrawal.sql
BEGIN;
INSERT INTO neon_auth."user"(id,email,"emailVerified",banned)
 VALUES ('fixture-withdrawal-banned','withdrawal-banned@example.invalid',true,true);
INSERT INTO atlas_app.entity_records(id,entity_type,owner_auth_user_id,status,payload,is_demo,legacy_source_id)
VALUES
 ('74000000-0000-4000-8000-000000000001','Company','owner','draft','{}',false,NULL),
 ('74000000-0000-4000-8000-000000000002','Company','owner','draft','{}',false,NULL),
 ('74000000-0000-4000-8000-000000000003','Company','owner','draft','{}',true,NULL),
 ('74000000-0000-4000-8000-000000000004','Company','owner','draft','{}',false,'fixture-old');
INSERT INTO atlas_app.company_document_quarantine(id,company_id,uploader_auth_user_id,document_type,file_format,content)
VALUES
 ('74100000-0000-4000-8000-000000000001','74000000-0000-4000-8000-000000000001','owner','vergi_levhasi','pdf',decode('255044462d','hex')),
 ('74100000-0000-4000-8000-000000000002','74000000-0000-4000-8000-000000000001','owner','ticaret_sicil','pdf',decode('255044462d','hex')),
 ('74100000-0000-4000-8000-000000000003','74000000-0000-4000-8000-000000000001','outsider','diger','pdf',decode('255044462d','hex'));
INSERT INTO atlas_app.company_verification_evidence(company_id,uploader_auth_user_id,artifact_id,document_type)
 VALUES ('74000000-0000-4000-8000-000000000001','owner','74100000-0000-4000-8000-000000000002','ticaret_sicil');
DO $test$ BEGIN
 IF has_function_privilege('anonymous','atlas_app.my_company_document_quarantine(uuid)','EXECUTE')
 OR has_function_privilege('anonymous','atlas_app.withdraw_company_document_quarantine(uuid,uuid)','EXECUTE')
 OR has_table_privilege('authenticated','atlas_app.company_document_withdrawals','SELECT')
 OR has_table_privilege('authenticated','atlas_app.company_document_withdrawals','INSERT')
 OR has_table_privilege('authenticated','atlas_app.company_document_withdrawals','DELETE')
 OR has_table_privilege('authenticated','atlas_app.company_document_withdrawals','UPDATE')
 THEN RAISE EXCEPTION 'Withdrawal grants unsafe'; END IF;
END $test$;
SET LOCAL ROLE authenticated;
DO $test$
DECLARE firm uuid:='74000000-0000-4000-8000-000000000001';
 upload uuid:='74100000-0000-4000-8000-000000000001'; actor text; bad_firm uuid; r jsonb; replacement uuid;
BEGIN
 FOREACH actor IN ARRAY ARRAY['unverified','outsider','invitee','fixture-withdrawal-banned']
 LOOP
  PERFORM set_config('atlas_test.user_id',actor,true);
  BEGIN PERFORM atlas_app.my_company_document_quarantine(firm);
   RAISE EXCEPTION 'Unauthorized list'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  BEGIN PERFORM atlas_app.withdraw_company_document_quarantine(firm,upload);
   RAISE EXCEPTION 'Unauthorized withdrawal'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 END LOOP;
 PERFORM set_config('atlas_test.user_id','owner',true);
 FOREACH bad_firm IN ARRAY ARRAY['74000000-0000-4000-8000-000000000003'::uuid,'74000000-0000-4000-8000-000000000004'::uuid]
 LOOP
  BEGIN PERFORM atlas_app.my_company_document_quarantine(bad_firm);
   RAISE EXCEPTION 'Demo/legacy list'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  BEGIN PERFORM atlas_app.withdraw_company_document_quarantine(bad_firm,upload);
   RAISE EXCEPTION 'Demo/legacy withdrawal'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 END LOOP;
 r:=atlas_app.my_company_document_quarantine(firm);
 IF r->'ok' IS DISTINCT FROM 'true'::jsonb OR jsonb_array_length(r->'items') IS DISTINCT FROM 2
 OR r-ARRAY['ok','company_id','items'] <> '{}'::jsonb
 OR EXISTS(SELECT 1 FROM jsonb_array_elements(r->'items') x(item)
    WHERE item-ARRAY['upload_id','type','format','size_bytes','uploaded_at','state'] <> '{}'::jsonb
       OR item->>'state' IS DISTINCT FROM 'quarantined')
 THEN RAISE EXCEPTION 'Unsafe list projection'; END IF;
 r:=atlas_app.my_company_document_quarantine('74000000-0000-4000-8000-000000000002');
 IF r->'items' IS DISTINCT FROM '[]'::jsonb THEN RAISE EXCEPTION 'Expected empty list'; END IF;
 BEGIN PERFORM atlas_app.withdraw_company_document_quarantine('74000000-0000-4000-8000-000000000002',upload);
  RAISE EXCEPTION 'Wrong company withdrawal'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 BEGIN PERFORM atlas_app.withdraw_company_document_quarantine(firm,'74100000-0000-4000-8000-000000000003');
  RAISE EXCEPTION 'Other uploader withdrawal'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 BEGIN PERFORM atlas_app.withdraw_company_document_quarantine(firm,'74100000-0000-4000-8000-000000000002');
  RAISE EXCEPTION 'Evidence-linked withdrawal'; EXCEPTION WHEN object_not_in_prerequisite_state THEN NULL; END;
 r:=atlas_app.withdraw_company_document_quarantine(firm,upload);
 IF r->>'state' IS DISTINCT FROM 'withdrawn' OR r->'changed' IS DISTINCT FROM 'true'::jsonb
 OR r-ARRAY['ok','upload_id','state','changed'] <> '{}'::jsonb THEN RAISE EXCEPTION 'Wrong withdrawal receipt'; END IF;
 r:=atlas_app.quarantine_company_document(firm,'vergi_levhasi','JVBERi0=');
 replacement:=(r->>'upload_id')::uuid;
 IF replacement IS NULL OR replacement=upload THEN RAISE EXCEPTION 'Replacement receipt invalid'; END IF;
 r:=atlas_app.withdraw_company_document_quarantine(firm,upload);
 IF r->'changed' IS DISTINCT FROM 'false'::jsonb THEN RAISE EXCEPTION 'Retry changed state'; END IF;
 r:=atlas_app.my_company_document_quarantine(firm);
 IF NOT EXISTS(SELECT 1 FROM jsonb_array_elements(r->'items') x(item) WHERE item->>'upload_id'=replacement::text)
 THEN RAISE EXCEPTION 'Old receipt removed replacement'; END IF;
END $test$;
RESET ROLE;
DO $test$ BEGIN
 IF (SELECT count(*) FROM atlas_app.company_document_withdrawals)<>1
 OR EXISTS(SELECT 1 FROM atlas_app.company_document_quarantine WHERE id='74100000-0000-4000-8000-000000000001')
 OR NOT EXISTS(SELECT 1 FROM atlas_app.company_document_quarantine WHERE id='74100000-0000-4000-8000-000000000002')
 OR (SELECT count(*) FROM atlas_app.company_verification_evidence WHERE company_id='74000000-0000-4000-8000-000000000001')<>1
 OR EXISTS(SELECT 1 FROM atlas_app.company_verification_intake WHERE company_id='74000000-0000-4000-8000-000000000001')
 OR NOT EXISTS(SELECT 1 FROM atlas_app.entity_records WHERE id='74000000-0000-4000-8000-000000000001' AND status='draft' AND payload='{}'::jsonb)
 THEN RAISE EXCEPTION 'Withdrawal changed protected state'; END IF;
END $test$;
ROLLBACK;
