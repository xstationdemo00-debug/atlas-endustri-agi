\set ON_ERROR_STOP on
\ir ../migrations/20261206_tender_draft_delete.sql
BEGIN;
INSERT INTO neon_auth."user"(id,email,"emailVerified",banned) VALUES
 ('delete-admin','delete-admin@example.invalid',true,false),
 ('delete-other','delete-other@example.invalid',true,false),
 ('delete-banned','delete-banned@example.invalid',true,true);
DO $test$ BEGIN
 IF has_function_privilege('anonymous','atlas_app.admin_delete_private_tender_draft(uuid,boolean)','EXECUTE')
 OR has_table_privilege('authenticated','atlas_app.tender_draft_deletion_receipts','SELECT')
 OR has_table_privilege('authenticated','atlas_app.tender_draft_deletion_receipts','INSERT')
 OR has_table_privilege('authenticated','atlas_app.tender_draft_deletion_receipts','UPDATE')
 OR has_table_privilege('authenticated','atlas_app.tender_draft_deletion_receipts','DELETE')
 THEN RAISE EXCEPTION 'Unexpected deletion grants'; END IF;
END $test$;
SET LOCAL ROLE authenticated;
DO $test$
DECLARE req uuid:='77100000-0000-4000-8000-000000000001'; d uuid; other_id uuid; r jsonb; a text;
 good jsonb:='[{"code":"A.01","description":"Private fixture","unit":"kg","quantity":1}]';
BEGIN
 PERFORM set_config('atlas_test.user_id','delete-admin',true);
 PERFORM set_config('atlas_test.member_role','{"role":"admin"}',true);
 r:=atlas_app.admin_create_tender_analysis_draft(req,'Private fixture',good);d:=(r->>'id')::uuid;
 PERFORM atlas_app.admin_stage_tender_draft_source(d,'quantity_csv',E'poz_kodu;aciklama;birim;miktar\nA.01;Private fixture;kg;1');
 PERFORM atlas_app.admin_stage_tender_draft_source(d,'technical_txt',E'[POZ: A.01]\nPrivate technical fixture');
 PERFORM atlas_app.admin_match_tender_draft_technical(d);
 PERFORM set_config('atlas_test.user_id','delete-other',true);
 r:=atlas_app.admin_create_tender_analysis_draft(req,'Unrelated fixture',good);other_id:=(r->>'id')::uuid;
 FOREACH a IN ARRAY ARRAY['unverified','delete-banned','delete-other',''] LOOP
  PERFORM set_config('atlas_test.user_id',a,true);
  BEGIN PERFORM atlas_app.admin_delete_private_tender_draft(d,true);RAISE EXCEPTION 'Unauthorized delete';
  EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 END LOOP;
 PERFORM set_config('atlas_test.user_id','delete-admin',true);
 PERFORM set_config('atlas_test.member_role','{"role":"member"}',true);
 BEGIN PERFORM atlas_app.admin_delete_private_tender_draft(d,true);RAISE EXCEPTION 'Member delete';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 PERFORM set_config('atlas_test.member_role','{"role":"admin"}',true);
 BEGIN PERFORM atlas_app.admin_delete_private_tender_draft(d,false);RAISE EXCEPTION 'Unconfirmed delete';
 EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 BEGIN PERFORM atlas_app.admin_delete_private_tender_draft(d,NULL);RAISE EXCEPTION 'Null confirmation';
 EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 r:=atlas_app.admin_delete_private_tender_draft(d,true);
 IF r IS DISTINCT FROM jsonb_build_object('ok',true,'draft_id',d,'state','deleted','removed_sources',2,'removed_technical',true,'changed',true)
 THEN RAISE EXCEPTION 'Invalid deletion receipt'; END IF;
 r:=atlas_app.admin_delete_private_tender_draft(d,true);
 IF r IS DISTINCT FROM jsonb_build_object('ok',true,'draft_id',d,'state','deleted','removed_sources',2,'removed_technical',true,'changed',false)
 THEN RAISE EXCEPTION 'Invalid retry receipt'; END IF;
 BEGIN PERFORM atlas_app.admin_create_tender_analysis_draft(req,'Private fixture',good);RAISE EXCEPTION 'Deleted draft resurrected';
 EXCEPTION WHEN object_not_in_prerequisite_state THEN NULL; END;
 BEGIN PERFORM atlas_app.admin_get_tender_draft_technical(d);RAISE EXCEPTION 'Deleted source read';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 BEGIN PERFORM atlas_app.admin_stage_tender_draft_source(d,'technical_txt','new');RAISE EXCEPTION 'Deleted source recreated';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 PERFORM set_config('atlas_test.user_id','delete-other',true);
 BEGIN PERFORM atlas_app.admin_delete_private_tender_draft(d,true);RAISE EXCEPTION 'Cross-owner receipt';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 r:=atlas_app.admin_get_my_tender_analysis_draft(other_id);
 IF r->>'id' IS DISTINCT FROM other_id::text THEN RAISE EXCEPTION 'Unrelated draft lost'; END IF;
END $test$;
RESET ROLE;
DO $test$ BEGIN
 IF (SELECT count(*) FROM atlas_app.tender_draft_deletion_receipts)<>1
 OR EXISTS(SELECT 1 FROM atlas_app.tender_analysis_drafts WHERE creator_auth_user_id='delete-admin')
 OR NOT EXISTS(SELECT 1 FROM atlas_app.tender_analysis_drafts WHERE creator_auth_user_id='delete-other')
 OR EXISTS(SELECT 1 FROM atlas_app.tender_draft_sources)
 OR EXISTS(SELECT 1 FROM atlas_app.tender_draft_technical_matches)
 OR EXISTS(SELECT 1 FROM atlas_app.tender_draft_deletion_receipts r WHERE to_jsonb(r)::text LIKE '%Private fixture%')
 THEN RAISE EXCEPTION 'Private draft deletion was incomplete'; END IF;
END $test$;
ROLLBACK;
