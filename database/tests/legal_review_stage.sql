\set ON_ERROR_STOP on
\ir ../migrations/20261211_legal_review_stage.sql
BEGIN;
INSERT INTO neon_auth."user"(id,email,"emailVerified",banned) VALUES
 ('legal-fixture-a','legal-a@example.invalid',true,false),
 ('legal-fixture-b','legal-b@example.invalid',true,false),
 ('legal-fixture-unverified','legal-u@example.invalid',false,false),
 ('legal-fixture-banned','legal-x@example.invalid',true,true);
INSERT INTO atlas_app.entity_records(id,entity_type,owner_auth_user_id,status,is_demo,legacy_source_id,updated_at,payload) VALUES
 ('77900000-0000-4000-8000-000000000001','LaunchComplianceTask','legal-fixture-a','pending',false,NULL,'2026-01-01 00:00:00+00','{"status":"todo","priority":"critical","blocks_paid_operations":true,"notes":"fixture evidence","other":"preserve"}'),
 ('77900000-0000-4000-8000-000000000002','LaunchComplianceTask','legal-fixture-a','pending',true,NULL,'2026-01-01 00:00:00+00','{"status":"todo"}'),
 ('77900000-0000-4000-8000-000000000003','LaunchComplianceTask','legal-fixture-a','pending',false,'fixture-legacy','2026-01-01 00:00:00+00','{"status":"todo"}'),
 ('77900000-0000-4000-8000-000000000004','LaunchComplianceTask','legal-fixture-a','pending',false,NULL,'2026-01-01 00:00:00+00','{"status":"done"}'),
 ('77900000-0000-4000-8000-000000000005','Company','legal-fixture-a','pending',false,NULL,'2026-01-01 00:00:00+00','{"status":"todo"}');
DO $$ BEGIN
 IF has_function_privilege('anonymous','atlas_app.admin_set_legal_review_stage(uuid,timestamptz,text,boolean)','EXECUTE')
 OR has_table_privilege('authenticated','atlas_app.legal_review_stage_events','SELECT')
 OR has_table_privilege('authenticated','atlas_app.legal_review_stage_events','INSERT')
 THEN RAISE EXCEPTION 'Unsafe legal review grants'; END IF;
END $$;
SET LOCAL ROLE authenticated;
DO $$
DECLARE target uuid:='77900000-0000-4000-8000-000000000001'; initial_stamp timestamptz:='2026-01-01 00:00:00+00'; stamp timestamptz; r jsonb; actor text; bad uuid; stage text;
BEGIN
 PERFORM set_config('atlas_test.member_role','{"role":"admin"}',true);
 FOREACH actor IN ARRAY ARRAY['','legal-fixture-b','legal-fixture-unverified','legal-fixture-banned'] LOOP
  PERFORM set_config('atlas_test.user_id',actor,true);
  BEGIN PERFORM atlas_app.admin_set_legal_review_stage(target,initial_stamp,'in_review',true); RAISE EXCEPTION 'Unauthorized write'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 END LOOP;
 PERFORM set_config('atlas_test.user_id','legal-fixture-a',true);
 PERFORM set_config('atlas_test.member_role','{"role":"member"}',true);
 BEGIN PERFORM atlas_app.admin_set_legal_review_stage(target,initial_stamp,'in_review',true); RAISE EXCEPTION 'Member write'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 PERFORM set_config('atlas_test.member_role','{"role":"admin"}',true);
 FOREACH bad IN ARRAY ARRAY['77900000-0000-4000-8000-000000000002','77900000-0000-4000-8000-000000000003','77900000-0000-4000-8000-000000000005']::uuid[] LOOP
  BEGIN PERFORM atlas_app.admin_set_legal_review_stage(bad,initial_stamp,'in_review',true); RAISE EXCEPTION 'Out of scope record'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 END LOOP;
 FOREACH stage IN ARRAY ARRAY['done','not_applicable','approved',NULL]::text[] LOOP
  BEGIN PERFORM atlas_app.admin_set_legal_review_stage(target,initial_stamp,stage,true); RAISE EXCEPTION 'Legal approval allowed'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 END LOOP;
 BEGIN PERFORM atlas_app.admin_set_legal_review_stage('77900000-0000-4000-8000-000000000004',initial_stamp,'todo',true); RAISE EXCEPTION 'Terminal state overwritten'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 BEGIN PERFORM atlas_app.admin_set_legal_review_stage(target,initial_stamp,'in_review',false); RAISE EXCEPTION 'Unconfirmed mutation'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 r:=atlas_app.admin_set_legal_review_stage(target,initial_stamp,'in_review',true);
 stamp:=(r->>'updated_at')::timestamptz;
 IF r->>'id' IS DISTINCT FROM target::text OR r->>'stage' IS DISTINCT FROM 'in_review'
 OR r->'changed' IS DISTINCT FROM 'true'::jsonb OR stamp IS NULL OR stamp<=initial_stamp THEN RAISE EXCEPTION 'Missing mutation receipt'; END IF;
 BEGIN PERFORM atlas_app.admin_set_legal_review_stage(target,initial_stamp,'in_progress',true); RAISE EXCEPTION 'Stale write'; EXCEPTION WHEN serialization_failure THEN NULL; END;
 r:=atlas_app.admin_set_legal_review_stage(target,stamp,'in_review',true);
 IF r->'changed' IS DISTINCT FROM 'false'::jsonb OR (r->>'updated_at')::timestamptz IS DISTINCT FROM stamp THEN RAISE EXCEPTION 'No-op mutated state'; END IF;
 r:=atlas_app.admin_set_legal_review_stage(target,stamp,'in_progress',true);
 IF r->>'stage' IS DISTINCT FROM 'in_progress' OR r->'changed' IS DISTINCT FROM 'true'::jsonb THEN RAISE EXCEPTION 'Second stage failed'; END IF;
END $$;
RESET ROLE;
DO $$ BEGIN
 IF (SELECT payload FROM atlas_app.entity_records WHERE id='77900000-0000-4000-8000-000000000001') IS DISTINCT FROM '{"status":"in_progress","priority":"critical","blocks_paid_operations":true,"notes":"fixture evidence","other":"preserve"}'::jsonb
 OR (SELECT status FROM atlas_app.entity_records WHERE id='77900000-0000-4000-8000-000000000001') IS DISTINCT FROM 'pending'
 OR (SELECT count(*) FROM atlas_app.legal_review_stage_events WHERE task_id='77900000-0000-4000-8000-000000000001' AND actor_auth_user_id='legal-fixture-a')<>2
 OR (SELECT count(*) FROM atlas_app.legal_review_stage_events)<>2
 THEN RAISE EXCEPTION 'Compliance flags or audit trail changed unexpectedly'; END IF;
END $$;
ROLLBACK;
