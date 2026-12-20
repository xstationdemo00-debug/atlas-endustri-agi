\set ON_ERROR_STOP on
\ir ../migrations/20261206_tender_draft_technical_matches.sql
BEGIN;
INSERT INTO neon_auth."user"(id,email,"emailVerified",banned) VALUES
 ('tech-admin','tech-admin@example.invalid',true,false),
 ('tech-other','tech-other@example.invalid',true,false),
 ('tech-banned','tech-banned@example.invalid',true,true);
INSERT INTO atlas_app.tender_analysis_drafts(id,creator_auth_user_id,request_id,title,items)
SELECT ('76500000-0000-4000-8000-00000000000'||n)::uuid,'tech-admin',
 ('76600000-0000-4000-8000-00000000000'||n)::uuid,'Fixture',
 '[{"code":"GASKI.BO.01","review_status":"pending"},{"code":"A.02","review_status":"pending"},{"code":"A.020","review_status":"pending"}]'::jsonb
FROM generate_series(1,5) n;
DO $test$ BEGIN
 IF has_function_privilege('anonymous','atlas_app.admin_match_tender_draft_technical(uuid)','EXECUTE')
 OR has_table_privilege('authenticated','atlas_app.tender_draft_technical_matches','SELECT')
 OR has_table_privilege('authenticated','atlas_app.tender_draft_technical_matches','INSERT')
 OR has_table_privilege('authenticated','atlas_app.tender_draft_technical_matches','UPDATE')
 OR has_table_privilege('authenticated','atlas_app.tender_draft_technical_matches','DELETE')
 THEN RAISE EXCEPTION 'Direct match access'; END IF;
END $test$;
SET LOCAL ROLE authenticated;
DO $test$
DECLARE d uuid:='76500000-0000-4000-8000-000000000001'; a text; r jsonb;
BEGIN
 PERFORM set_config('atlas_test.user_id','tech-admin',true);
 PERFORM set_config('atlas_test.member_role','{"role":"admin"}',true);
 BEGIN PERFORM atlas_app.admin_match_tender_draft_technical(d); RAISE EXCEPTION 'Missing source accepted';
 EXCEPTION WHEN object_not_in_prerequisite_state THEN NULL; END;
 PERFORM atlas_app.admin_stage_tender_draft_source(d,'technical_txt',
 chr(65279)||E'GASKİ.BO.01\r\nÇelik imalat\r\n[POZ: a.02]\r\nBir\r\n[POZ: A.02]\r\nİki\r\n[POZ: Z.99]\r\nDiğer');
 PERFORM set_config('atlas_test.member_role','{"role":"member"}',true);
 BEGIN PERFORM atlas_app.admin_match_tender_draft_technical(d); RAISE EXCEPTION 'Member match';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 PERFORM set_config('atlas_test.member_role','{"role":"admin"}',true);
 FOREACH a IN ARRAY ARRAY['unverified','tech-banned','tech-other',''] LOOP
  PERFORM set_config('atlas_test.user_id',a,true);
  BEGIN PERFORM atlas_app.admin_match_tender_draft_technical(d); RAISE EXCEPTION 'Unauthorized match';
  EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 END LOOP;
 PERFORM set_config('atlas_test.user_id','tech-admin',true);
 r:=atlas_app.admin_match_tender_draft_technical(d);
 IF r->'ok' IS DISTINCT FROM 'true'::jsonb OR r->>'state' IS DISTINCT FROM 'pending_review'
 OR r->'changed' IS DISTINCT FROM 'true'::jsonb OR r->'clauses_found' IS DISTINCT FROM '4'::jsonb
 OR r->'matched_to_items' IS DISTINCT FROM '1'::jsonb OR r->'duplicate_count' IS DISTINCT FROM '1'::jsonb
 OR r->'missing_count' IS DISTINCT FROM '2'::jsonb OR r->'unmatched_count' IS DISTINCT FROM '1'::jsonb
 OR r-ARRAY['ok','draft_id','state','changed','clauses_found','matched_to_items','duplicate_count','missing_count','unmatched_count'] <> '{}'::jsonb
 THEN RAISE EXCEPTION 'Match receipt invalid'; END IF;
 r:=atlas_app.admin_match_tender_draft_technical(d);
 IF r->'changed' IS DISTINCT FROM 'false'::jsonb THEN RAISE EXCEPTION 'Match retry changed'; END IF;
 PERFORM atlas_app.admin_stage_tender_draft_source('76500000-0000-4000-8000-000000000002','technical_txt',E'[POZ: ???]\nFixture');
 PERFORM atlas_app.admin_stage_tender_draft_source('76500000-0000-4000-8000-000000000003','technical_txt','No header');
 PERFORM atlas_app.admin_stage_tender_draft_source('76500000-0000-4000-8000-000000000004','technical_txt','[POZ: A.02]');
 PERFORM atlas_app.admin_stage_tender_draft_source('76500000-0000-4000-8000-000000000005','technical_txt',E'[POZ: A.02]\n'||repeat('x',10001));
 FOREACH a IN ARRAY ARRAY['2','3','4','5'] LOOP
  BEGIN PERFORM atlas_app.admin_match_tender_draft_technical(('76500000-0000-4000-8000-00000000000'||a)::uuid);
   RAISE EXCEPTION 'Invalid source matched';
  EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 END LOOP;
END $test$;
RESET ROLE;
DO $test$ BEGIN
 IF (SELECT count(*) FROM atlas_app.tender_draft_technical_matches)<>1
 OR NOT EXISTS(SELECT 1 FROM atlas_app.tender_draft_technical_matches WHERE
  result->'matches' = '[{"code":"GASKI.BO.01","source_section":"GASKI.BO.01","source_text":"Çelik imalat","source_line":1,"review_status":"pending"}]'::jsonb
  AND result->'duplicate_source_codes'='["A.02"]'::jsonb
  AND result->'missing_item_codes'='["A.02","A.020"]'::jsonb
  AND result->'unmatched_codes'='["Z.99"]'::jsonb)
 OR EXISTS(SELECT 1 FROM atlas_app.tender_analysis_drafts d CROSS JOIN LATERAL jsonb_array_elements(d.items) x(item) WHERE item->>'review_status' IS DISTINCT FROM 'pending')
 OR EXISTS(SELECT 1 FROM atlas_app.entity_records WHERE entity_type IN ('TenderAnalysis','TenderWorkItem','TenderWorkPackage','TenderTechnicalClause'))
 THEN RAISE EXCEPTION 'Unsafe technical persistence'; END IF;
END $test$;
ROLLBACK;
