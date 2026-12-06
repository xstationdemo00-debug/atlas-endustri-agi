\set ON_ERROR_STOP on
\ir ../migrations/20261206_tender_draft_technical_read.sql
BEGIN;
INSERT INTO neon_auth."user"(id,email,"emailVerified",banned) VALUES
 ('tech-read-admin','tech-read-admin@example.invalid',true,false),
 ('tech-read-other','tech-read-other@example.invalid',true,false),
 ('tech-read-banned','tech-read-banned@example.invalid',true,true);
INSERT INTO atlas_app.tender_analysis_drafts(id,creator_auth_user_id,request_id,title,items) VALUES
 ('76700000-0000-4000-8000-000000000001','tech-read-admin','76800000-0000-4000-8000-000000000001','Fixture',
 '[{"code":"A.01","description":"Fixture","unit":"kg","quantity":1,"position_no":1,"review_status":"pending"},{"code":"A.02","description":"Fixture","unit":"kg","quantity":2,"position_no":2,"review_status":"pending"}]');
DO $test$ BEGIN
 IF has_function_privilege('anonymous','atlas_app.admin_get_tender_draft_technical(uuid)','EXECUTE')
 OR has_table_privilege('authenticated','atlas_app.tender_draft_sources','SELECT')
 OR has_table_privilege('authenticated','atlas_app.tender_draft_technical_matches','SELECT')
 THEN RAISE EXCEPTION 'Direct private read access'; END IF;
END $test$;
SET LOCAL ROLE authenticated;
DO $test$
DECLARE d uuid:='76700000-0000-4000-8000-000000000001'; a text; r jsonb;
 spec text:=E'Private preamble\n[POZ: A.01]\nFixture clause\n[POZ: Z.01]\nPrivate unmatched';
BEGIN
 PERFORM set_config('atlas_test.user_id','tech-read-admin',true);
 PERFORM set_config('atlas_test.member_role','{"role":"admin"}',true);
 r:=atlas_app.admin_get_tender_draft_technical(d);
 IF r->>'state' IS DISTINCT FROM 'not_run' OR r->'result' IS DISTINCT FROM 'null'::jsonb
 OR r->'sources' IS DISTINCT FROM '[]'::jsonb
 THEN RAISE EXCEPTION 'Missing source state invalid'; END IF;
 PERFORM atlas_app.admin_stage_tender_draft_source(d,'technical_txt',spec);
 r:=atlas_app.admin_get_tender_draft_technical(d);
 IF r->>'state' IS DISTINCT FROM 'not_run' OR r->'result' IS DISTINCT FROM 'null'::jsonb
 OR r->'sources' IS DISTINCT FROM jsonb_build_array(jsonb_build_object('kind','technical_txt','byte_count',octet_length(spec),'state','pending_review'))
 THEN RAISE EXCEPTION 'Source metadata invalid'; END IF;
 PERFORM atlas_app.admin_match_tender_draft_technical(d);
 r:=atlas_app.admin_get_tender_draft_technical(d);
 IF r->'ok' IS DISTINCT FROM 'true'::jsonb OR r->>'draft_id' IS DISTINCT FROM d::text
 OR r->>'state' IS DISTINCT FROM 'pending_review'
 OR r->'result'->'clauses_found' IS DISTINCT FROM '2'::jsonb
 OR r->'result'->'matches' IS DISTINCT FROM '[{"code":"A.01","source_section":"A.01","source_text":"Fixture clause","source_line":2,"review_status":"pending"}]'::jsonb
 OR r->'result'->'missing_item_codes' IS DISTINCT FROM '["A.02"]'::jsonb
 OR r->'result'->'unmatched_codes' IS DISTINCT FROM '["Z.01"]'::jsonb
 OR r->'result'->'duplicate_source_codes' IS DISTINCT FROM '[]'::jsonb
 OR r-ARRAY['ok','draft_id','state','sources','result'] <> '{}'::jsonb
 OR (r->'result')-ARRAY['clauses_found','matches','missing_item_codes','unmatched_codes','duplicate_source_codes'] <> '{}'::jsonb
 OR r::text LIKE '%Private preamble%' OR r::text LIKE '%Private unmatched%'
 THEN RAISE EXCEPTION 'Read projection invalid'; END IF;
 PERFORM set_config('atlas_test.member_role','{"role":"member"}',true);
 BEGIN PERFORM atlas_app.admin_get_tender_draft_technical(d); RAISE EXCEPTION 'Member read';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 PERFORM set_config('atlas_test.member_role','{"role":"admin"}',true);
 FOREACH a IN ARRAY ARRAY['unverified','tech-read-banned','tech-read-other',''] LOOP
  PERFORM set_config('atlas_test.user_id',a,true);
  BEGIN PERFORM atlas_app.admin_get_tender_draft_technical(d); RAISE EXCEPTION 'Unauthorized read';
  EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 END LOOP;
 PERFORM set_config('atlas_test.user_id','tech-read-admin',true);
 BEGIN PERFORM atlas_app.admin_get_tender_draft_technical('76700000-0000-4000-8000-000000000099'); RAISE EXCEPTION 'Missing draft accepted';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
END $test$;
RESET ROLE;
-- Ensure accidental internal fields are not exposed by the read projection.
UPDATE atlas_app.tender_draft_technical_matches SET result=jsonb_set(result,'{matches,0,internal_note}','"fixture secret"'::jsonb)
 || '{"internal":"fixture secret"}'::jsonb;
SET LOCAL ROLE authenticated;
DO $test$
DECLARE r jsonb;
BEGIN
 PERFORM set_config('atlas_test.user_id','tech-read-admin',true);
 PERFORM set_config('atlas_test.member_role','{"role":"admin"}',true);
 r:=atlas_app.admin_get_tender_draft_technical('76700000-0000-4000-8000-000000000001');
 IF r::text LIKE '%fixture secret%' THEN RAISE EXCEPTION 'Internal field leaked'; END IF;
END $test$;
RESET ROLE;
DO $test$ BEGIN
 IF (SELECT count(*) FROM atlas_app.tender_draft_technical_matches)<>1
 OR (SELECT count(*) FROM atlas_app.tender_draft_sources)<>1
 OR NOT EXISTS(SELECT 1 FROM atlas_app.tender_draft_technical_matches WHERE result->>'internal'='fixture secret')
 OR EXISTS(SELECT 1 FROM atlas_app.tender_analysis_drafts d CROSS JOIN LATERAL jsonb_array_elements(d.items) x(item) WHERE item->>'review_status' IS DISTINCT FROM 'pending')
 THEN RAISE EXCEPTION 'Read mutated private data'; END IF;
END $test$;
ROLLBACK;
