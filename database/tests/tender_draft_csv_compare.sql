\set ON_ERROR_STOP on
\ir ../migrations/20261206_tender_draft_csv_compare.sql
BEGIN;
DO $test$
DECLARE r jsonb; bad text;
BEGIN
 r:=atlas_app.parse_private_tender_csv(chr(65279)||E'poz_kodu;aciklama;birim;miktar\r\nA.01;"Çelik; ""profil""\r\nmontaj";kg;12,5\r\nA.02;Fixture;adet;2');
 IF r IS DISTINCT FROM '[{"position_no":1,"code":"A.01","description":"Çelik; \"profil\"\nmontaj","unit":"kg","quantity":12.5,"review_status":"pending"},{"position_no":2,"code":"A.02","description":"Fixture","unit":"adet","quantity":2,"review_status":"pending"}]'::jsonb
 THEN RAISE EXCEPTION 'CSV quote or decimal parsing failed'; END IF;
 r:=atlas_app.parse_private_tender_csv(E'poz_kodu,aciklama,birim,miktar\nA.01,"Fixture, steel",kg,1.25\n');
 IF r->0->'quantity' IS DISTINCT FROM '1.25'::jsonb THEN RAISE EXCEPTION 'Comma CSV failed'; END IF;
 FOREACH bad IN ARRAY ARRAY[
 '', 'wrong', E'poz_kodu;aciklama;birim;miktar\nA.01;"broken;kg;1',
 E'poz_kodu;aciklama;birim;miktar\nA.01;"x"y;kg;1',
 E'poz_kodu;aciklama;birim;miktar\nA.01;x;kg;0',
 E'poz_kodu;aciklama;birim;miktar\nA.01;x;kg;1.1234567',
 E'poz_kodu;aciklama;birim;miktar\nA.01;x;kg;1\n a.01;y;kg;2',
 E'poz_kodu;aciklama;birim;miktar\nA.01;x;kg;1;extra'
 ] LOOP
  BEGIN PERFORM atlas_app.parse_private_tender_csv(bad); RAISE EXCEPTION 'Invalid CSV accepted';
  EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 END LOOP;
 IF has_function_privilege('authenticated','atlas_app.parse_private_tender_csv(text)','EXECUTE')
 OR has_function_privilege('anonymous','atlas_app.admin_compare_tender_draft_csv(uuid)','EXECUTE')
 THEN RAISE EXCEPTION 'Unexpected parser grants'; END IF;
END $test$;
INSERT INTO neon_auth."user"(id,email,"emailVerified",banned) VALUES
 ('csv-admin','csv-admin@example.invalid',true,false),
 ('csv-other','csv-other@example.invalid',true,false),
 ('csv-banned','csv-banned@example.invalid',true,true);
INSERT INTO atlas_app.tender_analysis_drafts(id,creator_auth_user_id,request_id,title,items)
SELECT ('76900000-0000-4000-8000-00000000000'||n)::uuid,'csv-admin',
 ('77000000-0000-4000-8000-00000000000'||n)::uuid,'Fixture',
 '[{"code":"A.01","description":"Fixture","unit":"kg","quantity":1,"position_no":1,"review_status":"pending"}]'::jsonb
FROM generate_series(1,3) n;
SET LOCAL ROLE authenticated;
DO $test$
DECLARE d uuid:='76900000-0000-4000-8000-000000000001'; a text; r jsonb;
BEGIN
 PERFORM set_config('atlas_test.user_id','csv-admin',true);
 PERFORM set_config('atlas_test.member_role','{"role":"admin"}',true);
 r:=atlas_app.admin_compare_tender_draft_csv(d);
 IF r->>'state' IS DISTINCT FROM 'no_source' OR r->'source_count' IS DISTINCT FROM 'null'::jsonb THEN RAISE EXCEPTION 'Missing source state'; END IF;
 PERFORM atlas_app.admin_stage_tender_draft_source(d,'quantity_csv',E'poz_kodu;aciklama;birim;miktar\nA.01;Fixture;kg;1');
 r:=atlas_app.admin_compare_tender_draft_csv(d);
 IF r IS DISTINCT FROM jsonb_build_object('ok',true,'draft_id',d,'state','consistent','source_count',1,'draft_count',1)
 THEN RAISE EXCEPTION 'CSV consistency failed'; END IF;
 PERFORM atlas_app.admin_stage_tender_draft_source('76900000-0000-4000-8000-000000000002','quantity_csv',E'poz_kodu;aciklama;birim;miktar\nA.01;Fixture;kg;2');
 r:=atlas_app.admin_compare_tender_draft_csv('76900000-0000-4000-8000-000000000002');
 IF r->>'state' IS DISTINCT FROM 'different' THEN RAISE EXCEPTION 'Different quantity accepted'; END IF;
 PERFORM atlas_app.admin_stage_tender_draft_source('76900000-0000-4000-8000-000000000003','quantity_csv','invalid');
 BEGIN PERFORM atlas_app.admin_compare_tender_draft_csv('76900000-0000-4000-8000-000000000003'); RAISE EXCEPTION 'Malformed source accepted';
 EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 PERFORM set_config('atlas_test.member_role','{"role":"member"}',true);
 BEGIN PERFORM atlas_app.admin_compare_tender_draft_csv(d); RAISE EXCEPTION 'Member read';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 PERFORM set_config('atlas_test.member_role','{"role":"admin"}',true);
 FOREACH a IN ARRAY ARRAY['unverified','csv-banned','csv-other',''] LOOP
  PERFORM set_config('atlas_test.user_id',a,true);
  BEGIN PERFORM atlas_app.admin_compare_tender_draft_csv(d); RAISE EXCEPTION 'Unauthorized compare';
  EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 END LOOP;
END $test$;
RESET ROLE;
DO $test$ BEGIN
 IF (SELECT count(*) FROM atlas_app.tender_draft_sources)<>3
 OR EXISTS(SELECT 1 FROM atlas_app.tender_analysis_drafts d CROSS JOIN LATERAL jsonb_array_elements(d.items) x(item) WHERE item->>'review_status' IS DISTINCT FROM 'pending')
 OR EXISTS(SELECT 1 FROM atlas_app.entity_records WHERE entity_type IN ('TenderAnalysis','TenderWorkItem','TenderWorkPackage','TenderTechnicalClause'))
 THEN RAISE EXCEPTION 'Comparison changed draft or public records'; END IF;
END $test$;
ROLLBACK;
