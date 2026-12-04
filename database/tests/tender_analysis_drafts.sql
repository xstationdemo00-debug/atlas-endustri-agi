\set ON_ERROR_STOP on
\ir ../migrations/20261204_tender_analysis_drafts.sql
BEGIN;
INSERT INTO neon_auth."user"(id,email,"emailVerified",banned) VALUES
 ('draft-admin','draft-admin@example.invalid',true,false),
 ('draft-admin2','draft-admin2@example.invalid',true,false),
 ('draft-banned','draft-banned@example.invalid',true,true);
DO $test$ BEGIN
 IF has_function_privilege('anonymous','atlas_app.admin_create_tender_analysis_draft(uuid,text,jsonb)','EXECUTE')
 OR has_table_privilege('authenticated','atlas_app.tender_analysis_drafts','SELECT')
 OR has_table_privilege('authenticated','atlas_app.tender_analysis_drafts','INSERT')
 OR has_table_privilege('authenticated','atlas_app.tender_analysis_drafts','UPDATE')
 OR has_table_privilege('authenticated','atlas_app.tender_analysis_drafts','DELETE')
 THEN RAISE EXCEPTION 'Direct draft access'; END IF;
END $test$;
SET LOCAL ROLE authenticated;
DO $test$
DECLARE req uuid:='76000000-0000-4000-8000-000000000001'; id1 uuid; r jsonb; invalid jsonb; actor text;
 good jsonb:='[{"code":"A.01","description":"Sentetik kaynak imalatı","unit":"kg","quantity":12.5},{"code":"A.02","description":"Montaj","unit":"adet","quantity":2}]';
BEGIN
 PERFORM set_config('atlas_test.user_id','owner',true);
 PERFORM set_config('atlas_test.member_role','{"role":"member"}',true);
 BEGIN PERFORM atlas_app.admin_create_tender_analysis_draft(req,'Fixture',good); RAISE EXCEPTION 'Member write';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 PERFORM set_config('atlas_test.member_role','{"role":"admin"}',true);
 FOREACH actor IN ARRAY ARRAY['unverified','draft-banned','']
 LOOP
  PERFORM set_config('atlas_test.user_id',actor,true);
  BEGIN PERFORM atlas_app.admin_create_tender_analysis_draft(req,'Fixture',good); RAISE EXCEPTION 'Blocked admin write';
  EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 END LOOP;
 PERFORM set_config('atlas_test.user_id','draft-admin',true);
 FOR invalid IN SELECT value FROM jsonb_array_elements(jsonb_build_array(
  '[]'::jsonb,'{}'::jsonb,
  '[{"code":"A.01","description":"Fixture","unit":"kg","quantity":1,"review_status":"confirmed"}]'::jsonb,
  '[{"code":"A.01","description":"Fixture","unit":"kg","quantity":1,"unit_price":10}]'::jsonb,
  '[{"code":"A.01","description":"Fixture","unit":"kg","quantity":0}]'::jsonb,
  '[{"code":"A.01","description":"Fixture","unit":"kg","quantity":"1"}]'::jsonb,
  '[{"code":"A.01","description":"Fixture","unit":"kg","quantity":0.0000001}]'::jsonb,
  '[{"code":"A.01","description":"Fixture","unit":"kg","quantity":1000000000}]'::jsonb,
  '[{"code":"=A","description":"Fixture","unit":"kg","quantity":1}]'::jsonb,
  '[{"code":"A.01","description":" ","unit":"kg","quantity":1}]'::jsonb,
  good||jsonb_build_array(jsonb_build_object('code','a.01','description','Duplicate','unit','kg','quantity',2))
 )) LOOP
  BEGIN PERFORM atlas_app.admin_create_tender_analysis_draft(req,'Fixture',invalid); RAISE EXCEPTION 'Invalid draft accepted';
  EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 END LOOP;
 r:=atlas_app.admin_create_tender_analysis_draft(req,' Fixture ',good);
 id1:=(r->>'id')::uuid;
 IF id1 IS NULL OR r->>'state' IS DISTINCT FROM 'draft' OR r->'changed' IS DISTINCT FROM 'true'::jsonb OR r->'item_count' IS DISTINCT FROM '2'::jsonb
 OR r-ARRAY['ok','id','state','item_count','changed'] <> '{}'::jsonb
 THEN RAISE EXCEPTION 'Draft receipt invalid'; END IF;
 r:=atlas_app.admin_create_tender_analysis_draft(req,'Fixture',good);
 IF r->>'id' IS DISTINCT FROM id1::text OR r->'changed' IS DISTINCT FROM 'false'::jsonb
 THEN RAISE EXCEPTION 'Retry duplicated draft'; END IF;
 BEGIN PERFORM atlas_app.admin_create_tender_analysis_draft(req,'Changed',good); RAISE EXCEPTION 'Changed retry accepted';
 EXCEPTION WHEN object_not_in_prerequisite_state THEN NULL; END;
 PERFORM set_config('atlas_test.user_id','draft-admin2',true);
 r:=atlas_app.admin_create_tender_analysis_draft(req,'Fixture 2',good);
 IF r->>'id' IS NOT DISTINCT FROM id1::text OR r->'changed' IS DISTINCT FROM 'true'::jsonb
 THEN RAISE EXCEPTION 'Cross-admin request leaked receipt'; END IF;
END $test$;
RESET ROLE;
DO $test$ BEGIN
 IF (SELECT count(*) FROM atlas_app.tender_analysis_drafts)<>2
 OR EXISTS(SELECT 1 FROM atlas_app.tender_analysis_drafts d CROSS JOIN LATERAL jsonb_array_elements(d.items) AS x(item)
  WHERE item->>'review_status' IS DISTINCT FROM 'pending'
  OR item-ARRAY['position_no','code','description','unit','quantity','review_status'] <> '{}'::jsonb)
 THEN RAISE EXCEPTION 'Unsafe draft persistence'; END IF;
 IF EXISTS(SELECT 1 FROM atlas_app.entity_records WHERE entity_type IN ('TenderAnalysis','TenderWorkItem','TenderWorkPackage','TenderTechnicalClause'))
 THEN RAISE EXCEPTION 'Private draft unexpectedly modified generic tender records'; END IF;
END $test$;
ROLLBACK;
