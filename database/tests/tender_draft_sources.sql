\set ON_ERROR_STOP on
\ir ../migrations/20261206_tender_draft_sources.sql
BEGIN;
INSERT INTO neon_auth."user"(id,email,"emailVerified",banned) VALUES
 ('source-admin','source-admin@example.invalid',true,false),
 ('source-other','source-other@example.invalid',true,false),
 ('source-banned','source-banned@example.invalid',true,true);
INSERT INTO atlas_app.tender_analysis_drafts(id,creator_auth_user_id,request_id,title,items) VALUES
 ('76300000-0000-4000-8000-000000000001','source-admin','76400000-0000-4000-8000-000000000001','Fixture',
 '[{"code":"A.01","description":"Fixture","unit":"kg","quantity":1,"position_no":1,"review_status":"pending"}]');
DO $test$ BEGIN
 IF has_function_privilege('anonymous','atlas_app.admin_stage_tender_draft_source(uuid,text,text)','EXECUTE')
 OR has_table_privilege('anonymous','atlas_app.tender_draft_sources','SELECT')
 OR has_table_privilege('authenticated','atlas_app.tender_draft_sources','SELECT')
 OR has_table_privilege('authenticated','atlas_app.tender_draft_sources','INSERT')
 OR has_table_privilege('authenticated','atlas_app.tender_draft_sources','UPDATE')
 OR has_table_privilege('authenticated','atlas_app.tender_draft_sources','DELETE')
 THEN RAISE EXCEPTION 'Direct source access'; END IF;
END $test$;
SET LOCAL ROLE authenticated;
DO $test$
DECLARE d uuid:='76300000-0000-4000-8000-000000000001'; a text; r jsonb;
 csv text:=E'poz_kodu;aciklama;birim;miktar\nA.01;Fixture;kg;1';
 spec text:=E'A.01\nSentetik çelik tarif';
BEGIN
 PERFORM set_config('atlas_test.user_id','source-admin',true);
 PERFORM set_config('atlas_test.member_role','{"role":"member"}',true);
 BEGIN PERFORM atlas_app.admin_stage_tender_draft_source(d,'quantity_csv',csv); RAISE EXCEPTION 'Member write';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 PERFORM set_config('atlas_test.member_role','{"role":"admin"}',true);
 FOREACH a IN ARRAY ARRAY['unverified','source-banned','source-other','']
 LOOP
  PERFORM set_config('atlas_test.user_id',a,true);
  BEGIN PERFORM atlas_app.admin_stage_tender_draft_source(d,'quantity_csv',csv); RAISE EXCEPTION 'Unauthorized source write';
  EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 END LOOP;
 PERFORM set_config('atlas_test.user_id','source-admin',true);
 BEGIN PERFORM atlas_app.admin_stage_tender_draft_source('76300000-0000-4000-8000-000000000099','quantity_csv',csv); RAISE EXCEPTION 'Missing draft';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 BEGIN PERFORM atlas_app.admin_stage_tender_draft_source(d,'pdf',csv); RAISE EXCEPTION 'Invalid kind';
 EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 FOREACH a IN ARRAY ARRAY[NULL::text,'',E' \t\n',chr(1),repeat('x',1000001),repeat('ç',500001)]
 LOOP
  BEGIN PERFORM atlas_app.admin_stage_tender_draft_source(d,'quantity_csv',a); RAISE EXCEPTION 'Invalid text accepted';
  EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 END LOOP;
 r:=atlas_app.admin_stage_tender_draft_source(d,'quantity_csv',csv);
 IF r->'ok' IS DISTINCT FROM 'true'::jsonb OR r->>'draft_id' IS DISTINCT FROM d::text
 OR r->>'source_kind' IS DISTINCT FROM 'quantity_csv' OR r->>'state' IS DISTINCT FROM 'pending_review'
 OR r->'byte_count' IS DISTINCT FROM to_jsonb(octet_length(csv)) OR r->'changed' IS DISTINCT FROM 'true'::jsonb
 OR r-ARRAY['ok','draft_id','source_kind','state','byte_count','changed'] <> '{}'::jsonb
 THEN RAISE EXCEPTION 'Invalid source receipt'; END IF;
 r:=atlas_app.admin_stage_tender_draft_source(d,'quantity_csv',csv);
 IF r->'changed' IS DISTINCT FROM 'false'::jsonb THEN RAISE EXCEPTION 'Retry changed source'; END IF;
 BEGIN PERFORM atlas_app.admin_stage_tender_draft_source(d,'quantity_csv',csv||'x'); RAISE EXCEPTION 'Silent replacement';
 EXCEPTION WHEN object_not_in_prerequisite_state THEN NULL; END;
 r:=atlas_app.admin_stage_tender_draft_source(d,'technical_txt',spec);
 IF r->'byte_count' IS DISTINCT FROM to_jsonb(octet_length(spec)) OR r->'changed' IS DISTINCT FROM 'true'::jsonb
 THEN RAISE EXCEPTION 'Technical source receipt invalid'; END IF;
 PERFORM set_config('atlas_test.user_id','source-other',true);
 BEGIN PERFORM atlas_app.admin_stage_tender_draft_source(d,'quantity_csv',csv); RAISE EXCEPTION 'Cross-admin retry leaked';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
END $test$;
RESET ROLE;
DO $test$ BEGIN
 IF (SELECT count(*) FROM atlas_app.tender_draft_sources)<>2
 OR NOT EXISTS(SELECT 1 FROM atlas_app.tender_draft_sources WHERE source_kind='quantity_csv' AND source_text=E'poz_kodu;aciklama;birim;miktar\nA.01;Fixture;kg;1')
 OR NOT EXISTS(SELECT 1 FROM atlas_app.tender_analysis_drafts WHERE items->0->>'review_status'='pending')
 OR EXISTS(SELECT 1 FROM atlas_app.entity_records WHERE entity_type IN ('TenderAnalysis','TenderWorkItem','TenderWorkPackage','TenderTechnicalClause'))
 THEN RAISE EXCEPTION 'Source staging modified approval or leaked to generic records'; END IF;
END $test$;
ROLLBACK;
