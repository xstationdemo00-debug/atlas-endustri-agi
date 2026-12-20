\set ON_ERROR_STOP on
\ir ../migrations/20261206_private_pilot_drafts.sql
BEGIN;
DO $$ BEGIN
 IF has_table_privilege('authenticated','atlas_app.private_pilot_drafts','SELECT') OR has_function_privilege('anonymous','atlas_app.admin_private_pilot(text,text,uuid,uuid,integer,jsonb)','EXECUTE') THEN RAISE EXCEPTION 'Unsafe pilot grants'; END IF;
END $$;
SET LOCAL ROLE authenticated;
DO $$
DECLARE req uuid:='77600000-0000-4000-8000-000000000001'; a uuid; b uuid; r jsonb; rev integer;
 ef jsonb:='{"title":"Fixture efficiency","scope":"","project_reference":"","region":"","review_note":"","employer_type":"private_company","status":"review_pending","baseline_total_cost":100,"actual_total_cost":90,"planned_days":10,"actual_days":10,"worker_count":10,"accepted_work_units":0,"employer_share_pct":40,"workers_share_pct":30,"contractor_share_pct":20,"atlas_share_pct":10,"scope_verified":false,"quality_accepted":false,"hse_verified":false,"wages_paid_verified":false,"overtime_paid_verified":false,"evidence_verified":false,"agreement_verified":false,"public_legal_clearance":false,"is_demo":false}'::jsonb; fl jsonb:='{"title":"Fixture","requesting_company":"Fixture","scope":"Fixture","output_definition":"Fixture","acceptance_criteria":"Fixture","required_skills":"Fixture","deadline_note":"Fixture","review_note":"Fixture","category":"digital_catalog","delivery_mode":"either","legal_model":"undetermined","status":"review_pending","currency":"TRY","created_from":"admin","estimated_hours":1,"offered_gross_budget":1,"tasks_quantity":1,"approved_payer":false,"work_scope_verified":false,"budget_verified":false,"payment_route_verified":false,"contractual_model_reviewed":false,"privacy_reviewed":false,"complaint_route_defined":false,"is_demo":false,"public_visible":false}'::jsonb;
BEGIN
 PERFORM set_config('atlas_test.user_id','owner',true);PERFORM set_config('atlas_test.member_role','{"role":"member"}',true);
 BEGIN PERFORM atlas_app.admin_private_pilot('EfficiencyPilot','list');RAISE EXCEPTION 'Member access'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 PERFORM set_config('atlas_test.user_id','admin',true);PERFORM set_config('atlas_test.member_role','{"role":"admin"}',true);
 r:=atlas_app.admin_private_pilot('EfficiencyPilot','create',NULL,req,NULL,ef);a:=(r->>'id')::uuid;rev:=(r->>'revision')::integer;
 IF a IS NULL OR rev<>1 OR r->'changed'<>'true'::jsonb THEN RAISE EXCEPTION 'Efficiency creation'; END IF;
 IF atlas_app.admin_private_pilot('EfficiencyPilot','list')->'items'->0->>'status'<>'draft' THEN RAISE EXCEPTION 'False review eligibility'; END IF;
 r:=atlas_app.admin_private_pilot('EfficiencyPilot','create',NULL,req,NULL,ef);
 IF r->>'id'<>a::text OR r->'changed'<>'false'::jsonb THEN RAISE EXCEPTION 'Replay duplicated'; END IF;
 BEGIN PERFORM atlas_app.admin_private_pilot('EfficiencyPilot','create',NULL,gen_random_uuid(),NULL,ef||'{"employer_share_pct":41}');RAISE EXCEPTION 'Invalid shares'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 r:=atlas_app.admin_private_pilot('EfficiencyPilot','update',a,NULL,rev,ef||'{"title":"Updated fixture","scope_verified":true,"quality_accepted":true,"hse_verified":true,"wages_paid_verified":true,"overtime_paid_verified":true,"evidence_verified":true,"agreement_verified":true}');
 IF r->>'revision'<>'2' OR atlas_app.admin_private_pilot('EfficiencyPilot','list')->'items'->0->>'status'<>'review_pending' THEN RAISE EXCEPTION 'Review status'; END IF;
 BEGIN PERFORM atlas_app.admin_private_pilot('EfficiencyPilot','update',a,NULL,rev,ef);RAISE EXCEPTION 'Stale update'; EXCEPTION WHEN serialization_failure THEN NULL; END;
 r:=atlas_app.admin_private_pilot('FlexibleWorkPilot','create',NULL,req,NULL,fl);b:=(r->>'id')::uuid;
 IF a=b OR b IS NULL OR atlas_app.admin_private_pilot('FlexibleWorkPilot','list')->'items'->0->>'status'<>'draft' THEN RAISE EXCEPTION 'Flexible creation'; END IF;
 BEGIN PERFORM atlas_app.admin_private_pilot('FlexibleWorkPilot','update',b,NULL,1,fl||'{"public_visible":true}');RAISE EXCEPTION 'Published private pilot'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 BEGIN PERFORM atlas_app.admin_private_pilot('FlexibleWorkPilot','update',b,NULL,1,fl||'{"payment_approved":true}');RAISE EXCEPTION 'Payment flag'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 BEGIN PERFORM atlas_app.admin_private_pilot('EfficiencyPilot','update',b,NULL,1,ef);RAISE EXCEPTION 'Cross-kind update'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 PERFORM set_config('atlas_test.user_id','owner',true);
 IF atlas_app.admin_private_pilot('EfficiencyPilot','list') IS DISTINCT FROM '{"ok":true,"items":[]}'::jsonb THEN RAISE EXCEPTION 'Cross-admin disclosure'; END IF;
 BEGIN PERFORM atlas_app.admin_private_pilot('EfficiencyPilot','update',a,NULL,2,ef);RAISE EXCEPTION 'Cross-admin update'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
END $$;
RESET ROLE;
DO $$ BEGIN
 IF (SELECT count(*) FROM atlas_app.private_pilot_drafts)<>2 OR EXISTS(SELECT 1 FROM atlas_app.entity_records WHERE payload->>'title' IN ('Fixture efficiency','Updated fixture')) THEN RAISE EXCEPTION 'Private draft escaped'; END IF;
END $$;
ROLLBACK;
