\set ON_ERROR_STOP on
\ir ../migrations/20261206_private_opportunity.sql
BEGIN;
DO $$ BEGIN
 IF has_table_privilege('authenticated','atlas_app.private_opportunities','SELECT') OR has_function_privilege('anonymous','atlas_app.admin_private_opportunity(text,uuid,uuid,integer,jsonb)','EXECUTE') THEN RAISE EXCEPTION 'Unsafe opportunity grants'; END IF;
END $$;
SET LOCAL ROLE authenticated;
DO $$
DECLARE req uuid:='77500000-0000-4000-8000-000000000001'; opp uuid; rev integer; r jsonb; input jsonb:='{"title":"Fixture opportunity","buyer_name":"Fixture buyer","buyer_type":"private_company","opportunity_type":"market_intelligence","source_platform":"Fixture","source_url":"https://example.invalid/fixture","notice_reference":"","country":"Türkiye","city":"Ankara","description":"Fixture","deadline":"2030-01-01","industry":"Welding","solution_mode":"undecided"}'::jsonb;
BEGIN
 PERFORM set_config('atlas_test.user_id','owner',true);PERFORM set_config('atlas_test.member_role','{"role":"member"}',true);
 BEGIN PERFORM atlas_app.admin_private_opportunity('list');RAISE EXCEPTION 'Member list'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 PERFORM set_config('atlas_test.user_id','admin',true);PERFORM set_config('atlas_test.member_role','{"role":"admin"}',true);
 BEGIN PERFORM atlas_app.admin_private_opportunity('create',NULL,req,NULL,input||'{"public_visible":true}');RAISE EXCEPTION 'Unsafe public flag'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 r:=atlas_app.admin_private_opportunity('create',NULL,req,NULL,input);opp:=(r->>'id')::uuid;rev:=(r->>'revision')::integer;
 IF opp IS NULL OR rev<>1 OR r->'changed'<>'true'::jsonb THEN RAISE EXCEPTION 'Create receipt'; END IF;
 r:=atlas_app.admin_private_opportunity('create',NULL,req,NULL,input);
 IF r->>'id'<>opp::text OR r->'changed'<>'false'::jsonb THEN RAISE EXCEPTION 'Duplicate create'; END IF;
 r:=atlas_app.admin_private_opportunity('list');
 IF jsonb_array_length(r->'items')<>1 OR jsonb_array_length(r->'items'->0->'tasks')<>11 OR r->'items'->0->'public_visible'<>'false'::jsonb OR (r->'items'->0)?'owner_auth_user_id' THEN RAISE EXCEPTION 'Invalid projection'; END IF;
 BEGIN PERFORM atlas_app.admin_private_opportunity('advance',opp,NULL,rev);RAISE EXCEPTION 'Premature advance'; EXCEPTION WHEN object_not_in_prerequisite_state THEN NULL; END;
 r:=atlas_app.admin_private_opportunity('update',opp,NULL,rev,'{"verification_status":"source_checked"}');rev:=(r->>'revision')::integer;
 BEGIN PERFORM atlas_app.admin_private_opportunity('task',opp,NULL,1,'{"task_no":1,"status":"done"}');RAISE EXCEPTION 'Stale change'; EXCEPTION WHEN serialization_failure THEN NULL; END;
 r:=atlas_app.admin_private_opportunity('task',opp,NULL,rev,'{"task_no":1,"status":"done"}');rev:=(r->>'revision')::integer;
 r:=atlas_app.admin_private_opportunity('advance',opp,NULL,rev);rev:=(r->>'revision')::integer;
 IF atlas_app.admin_private_opportunity('list')->'items'->0->>'process_stage'<>'qualification' THEN RAISE EXCEPTION 'Stage advance failed'; END IF;
 BEGIN PERFORM atlas_app.admin_private_opportunity('task',opp,NULL,rev,'{"task_no":1,"status":"todo"}');RAISE EXCEPTION 'Past task reopened'; EXCEPTION WHEN object_not_in_prerequisite_state THEN NULL; END;
 BEGIN PERFORM atlas_app.admin_private_opportunity('update',opp,NULL,rev,'{"public_visible":true}');RAISE EXCEPTION 'Unsafe update'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 PERFORM set_config('atlas_test.user_id','owner',true);
 IF atlas_app.admin_private_opportunity('list') IS DISTINCT FROM '{"ok":true,"items":[]}'::jsonb THEN RAISE EXCEPTION 'Cross-admin disclosure'; END IF;
 BEGIN PERFORM atlas_app.admin_private_opportunity('update',opp,NULL,rev,'{"bid_decision":"pursue"}');RAISE EXCEPTION 'Cross-admin mutation'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
END $$;
RESET ROLE;
DO $$ BEGIN
 IF (SELECT count(*) FROM atlas_app.private_opportunities)<>1 OR EXISTS(SELECT 1 FROM atlas_app.entity_records WHERE payload->>'title'='Fixture opportunity') THEN RAISE EXCEPTION 'Private opportunity escaped'; END IF;
END $$;
ROLLBACK;
