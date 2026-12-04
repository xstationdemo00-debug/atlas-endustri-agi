\set ON_ERROR_STOP on
\ir ../migrations/20261204_tender_analysis_draft_read.sql
BEGIN;
INSERT INTO neon_auth."user"(id,email,"emailVerified",banned) VALUES
 ('draft-read-admin','draft-read-admin@example.invalid',true,false),
 ('draft-read-other','draft-read-other@example.invalid',true,false),
 ('draft-read-banned','draft-read-banned@example.invalid',true,true);
INSERT INTO atlas_app.tender_analysis_drafts(id,creator_auth_user_id,request_id,title,items,created_at)
VALUES
 ('76100000-0000-4000-8000-000000000001','draft-read-admin','76200000-0000-4000-8000-000000000001','Fixture old',
 '[{"code":"A.01","description":"Fixture steel","unit":"kg","quantity":12.5,"position_no":1,"review_status":"pending","secret":"fixture-only"}]','2026-12-04 01:00Z'),
 ('76100000-0000-4000-8000-000000000002','draft-read-admin','76200000-0000-4000-8000-000000000002','Fixture new',
 '[{"code":"A.02","description":"Fixture assembly","unit":"adet","quantity":2,"position_no":1,"review_status":"pending"}]','2026-12-04 02:00Z'),
 ('76100000-0000-4000-8000-000000000003','draft-read-other','76200000-0000-4000-8000-000000000001','Other fixture',
 '[{"code":"A.03","description":"Other fixture","unit":"m","quantity":1,"position_no":1,"review_status":"pending"}]','2026-12-04 03:00Z');
DO $test$ BEGIN
 IF has_function_privilege('anonymous','atlas_app.admin_list_my_tender_analysis_drafts(integer)','EXECUTE')
 OR has_function_privilege('anonymous','atlas_app.admin_get_my_tender_analysis_draft(uuid)','EXECUTE')
 OR has_table_privilege('authenticated','atlas_app.tender_analysis_drafts','SELECT')
 THEN RAISE EXCEPTION 'Direct private read access'; END IF;
END $test$;
SET LOCAL ROLE authenticated;
DO $test$
DECLARE r jsonb; actor text; draft_id uuid:='76100000-0000-4000-8000-000000000001';
BEGIN
 PERFORM set_config('atlas_test.user_id','draft-read-admin',true);
 PERFORM set_config('atlas_test.member_role','{"role":"member"}',true);
 BEGIN PERFORM atlas_app.admin_list_my_tender_analysis_drafts(); RAISE EXCEPTION 'Member list';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 BEGIN PERFORM atlas_app.admin_get_my_tender_analysis_draft(draft_id); RAISE EXCEPTION 'Member detail';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 PERFORM set_config('atlas_test.member_role','{"role":"admin"}',true);
 FOREACH actor IN ARRAY ARRAY['unverified','draft-read-banned','']
 LOOP
  PERFORM set_config('atlas_test.user_id',actor,true);
  BEGIN PERFORM atlas_app.admin_list_my_tender_analysis_drafts(); RAISE EXCEPTION 'Blocked admin list';
  EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  BEGIN PERFORM atlas_app.admin_get_my_tender_analysis_draft(draft_id); RAISE EXCEPTION 'Blocked admin detail';
  EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 END LOOP;
 PERFORM set_config('atlas_test.user_id','draft-read-admin',true);
 r:=atlas_app.admin_list_my_tender_analysis_drafts(1);
 IF jsonb_array_length(r->'items') IS DISTINCT FROM 1 OR r->'items'->0->>'id' IS DISTINCT FROM '76100000-0000-4000-8000-000000000002'
 THEN RAISE EXCEPTION 'Limit/order invalid'; END IF;
 r:=atlas_app.admin_list_my_tender_analysis_drafts();
 IF r->'ok' IS DISTINCT FROM 'true'::jsonb OR jsonb_array_length(r->'items') IS DISTINCT FROM 2
 OR EXISTS(SELECT 1 FROM jsonb_array_elements(r->'items') x(item)
  WHERE item-ARRAY['id','title','created_at','state','item_count'] <> '{}'::jsonb)
 THEN RAISE EXCEPTION 'List projection invalid'; END IF;
 BEGIN PERFORM atlas_app.admin_list_my_tender_analysis_drafts(51); RAISE EXCEPTION 'Oversized list';
 EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 r:=atlas_app.admin_get_my_tender_analysis_draft(draft_id);
 IF r->>'id' IS DISTINCT FROM draft_id::text OR r->>'state' IS DISTINCT FROM 'draft'
 OR r->'item_count' IS DISTINCT FROM '1'::jsonb
 OR r->'items'->0->>'review_status' IS DISTINCT FROM 'pending'
 OR r->'items'->0->'quantity' IS DISTINCT FROM '12.5'::jsonb
 OR r-ARRAY['ok','id','title','created_at','state','item_count','items'] <> '{}'::jsonb
 OR (r->'items'->0)-ARRAY['position_no','code','description','unit','quantity','review_status'] <> '{}'::jsonb
 THEN RAISE EXCEPTION 'Detail projection invalid'; END IF;
 BEGIN PERFORM atlas_app.admin_get_my_tender_analysis_draft('76100000-0000-4000-8000-000000000003'); RAISE EXCEPTION 'Cross-admin detail';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 PERFORM set_config('atlas_test.user_id','draft-read-other',true);
 BEGIN PERFORM atlas_app.admin_get_my_tender_analysis_draft(draft_id); RAISE EXCEPTION 'Cross-admin detail';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
END $test$;
RESET ROLE;
DO $test$ BEGIN
 IF (SELECT count(*) FROM atlas_app.tender_analysis_drafts)<>3
 OR NOT EXISTS(SELECT 1 FROM atlas_app.tender_analysis_drafts WHERE id='76100000-0000-4000-8000-000000000001' AND items->0->>'secret'='fixture-only')
 THEN RAISE EXCEPTION 'Read changed draft'; END IF;
END $test$;
ROLLBACK;
