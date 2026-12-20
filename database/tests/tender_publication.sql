\set ON_ERROR_STOP on
\ir ../migrations/20261206_tender_publication.sql
BEGIN;
INSERT INTO atlas_app.entity_records(id,entity_type,owner_auth_user_id,legacy_source_id,status,is_demo,payload)
VALUES ('77400000-0000-4000-8000-000000000001','ProjectOpportunity',NULL,'fixture-review','pending',false,'{"notice_reference":"2026/12345","title":"Fixture","private_contact":"never-project","public_visible":false}'),
 ('77400000-0000-4000-8000-000000000002','ProjectOpportunity',NULL,'fixture-demo','pending',true,'{"notice_reference":"2026/12346"}'),
 ('77400000-0000-4000-8000-000000000003','ProjectOpportunity','owner',NULL,'pending',false,'{"notice_reference":"2026/12347"}');
DO $$ BEGIN
 IF has_function_privilege('anonymous','atlas_app.admin_tender_publication_list()','EXECUTE')
 OR has_function_privilege('anonymous','atlas_app.admin_set_tender_publication(uuid,timestamptz,text,jsonb,boolean)','EXECUTE') THEN RAISE EXCEPTION 'Anonymous publication grant'; END IF;
END $$;
SET LOCAL ROLE authenticated;
DO $$
DECLARE target uuid:='77400000-0000-4000-8000-000000000001'; stamp timestamptz; prev timestamptz; r jsonb;
 patch jsonb:='{"title":"Fixture tender","public_summary":"Fixture public summary for source review.","official_source_url":"https://ekap.kik.gov.tr/fixture","deadline":"2030-01-01","deadline_time":"12:30","city":"Ankara","industry":"Welding"}';
BEGIN
 PERFORM set_config('atlas_test.user_id','owner',true);PERFORM set_config('atlas_test.member_role','{"role":"member"}',true);
 BEGIN PERFORM atlas_app.admin_tender_publication_list();RAISE EXCEPTION 'Member list'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 BEGIN PERFORM atlas_app.admin_set_tender_publication(target,now(),'publish',patch,true);RAISE EXCEPTION 'Member publish'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 PERFORM set_config('atlas_test.user_id','admin',true);PERFORM set_config('atlas_test.member_role','{"role":"admin"}',true);
 patch:=patch||jsonb_build_object('deadline',to_char(current_date+30,'YYYY-MM-DD'));
 r:=atlas_app.admin_tender_publication_list();
 IF r->>'ok'<>'true' OR r::text LIKE '%never-project%' OR r::text LIKE '%77400000-0000-4000-8000-000000000002%' OR r::text LIKE '%77400000-0000-4000-8000-000000000003%' THEN RAISE EXCEPTION 'Unsafe list projection'; END IF;
 SELECT (v->>'updated_at')::timestamptz INTO stamp FROM jsonb_array_elements(r->'items') v WHERE v->>'id'=target::text;
 IF stamp IS NULL THEN RAISE EXCEPTION 'Missing record'; END IF;
 BEGIN PERFORM atlas_app.admin_set_tender_publication(target,stamp,'publish',patch,false);RAISE EXCEPTION 'Unconfirmed publish'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 BEGIN PERFORM atlas_app.admin_set_tender_publication(target,stamp,'publish',patch||'{"official_source_url":"https://ekap.kik.gov.tr.evil.invalid/"}',true);RAISE EXCEPTION 'Invalid host'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 BEGIN PERFORM atlas_app.admin_set_tender_publication(target,stamp,'publish',patch||'{"deadline":"2030-02-30"}',true);RAISE EXCEPTION 'Invalid date'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 BEGIN PERFORM atlas_app.admin_set_tender_publication(target,stamp,'publish',patch||'{"owner_auth_user_id":"admin"}',true);RAISE EXCEPTION 'Unknown patch'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 BEGIN PERFORM atlas_app.admin_set_tender_publication('77400000-0000-4000-8000-000000000002',stamp,'publish',patch,true);RAISE EXCEPTION 'Demo publish'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 BEGIN PERFORM atlas_app.admin_set_tender_publication('77400000-0000-4000-8000-000000000003',stamp,'publish',patch,true);RAISE EXCEPTION 'Owned private publish'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 BEGIN
  PERFORM atlas_app.admin_set_tender_publication(target,stamp,'publish',
   patch||jsonb_build_object('deadline',to_char(clock_timestamp() AT TIME ZONE 'Europe/Istanbul','YYYY-MM-DD'),
                              'deadline_time',to_char(clock_timestamp() AT TIME ZONE 'Europe/Istanbul','HH24:MI')),true);
  RAISE EXCEPTION 'Expired tender accepted';
 EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 r:=atlas_app.admin_set_tender_publication(target,stamp,'publish',patch,true);
 IF r->>'state'<>'published' OR r->'public_visible'<>'true'::jsonb THEN RAISE EXCEPTION 'Publish receipt'; END IF;
 prev:=stamp;stamp:=(r->>'updated_at')::timestamptz;
 BEGIN PERFORM atlas_app.admin_set_tender_publication(target,prev,'withdraw','{}',true);RAISE EXCEPTION 'Stale update'; EXCEPTION WHEN serialization_failure THEN NULL; END;
END $$;
RESET ROLE;
DO $$ BEGIN
 IF NOT EXISTS(SELECT 1 FROM atlas_app.published_tenders WHERE id='77400000-0000-4000-8000-000000000001' AND title='Fixture tender')
 OR NOT EXISTS(SELECT 1 FROM atlas_app.entity_records WHERE id='77400000-0000-4000-8000-000000000001' AND payload->>'private_contact'='never-project' AND owner_auth_user_id IS NULL AND legacy_source_id='fixture-review')
 THEN RAISE EXCEPTION 'Public view or source identity incorrect'; END IF;
END $$;
SET LOCAL ROLE authenticated;
DO $$
DECLARE target uuid:='77400000-0000-4000-8000-000000000001'; stamp timestamptz; r jsonb;
BEGIN
 PERFORM set_config('atlas_test.user_id','admin',true);PERFORM set_config('atlas_test.member_role','{"role":"admin"}',true);
 SELECT (v->>'updated_at')::timestamptz INTO stamp FROM jsonb_array_elements(atlas_app.admin_tender_publication_list()->'items') v WHERE v->>'id'=target::text;
 r:=atlas_app.admin_set_tender_publication(target,stamp,'withdraw','{}',true);
 IF r->>'state'<>'withdrawn' OR r->'public_visible'<>'false'::jsonb THEN RAISE EXCEPTION 'Withdraw receipt'; END IF;
END $$;
RESET ROLE;
DO $$ BEGIN
 IF EXISTS(SELECT 1 FROM atlas_app.published_tenders WHERE id='77400000-0000-4000-8000-000000000001') THEN RAISE EXCEPTION 'Withdraw still public'; END IF;
END $$;
ROLLBACK;
