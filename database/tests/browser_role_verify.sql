\set ON_ERROR_STOP on
DO $$ BEGIN
 IF NOT EXISTS(SELECT 1 FROM atlas_app.entity_records
  WHERE id='77880000-0000-4000-8000-000000000001' AND legacy_source_id='ci-import'
   AND owner_auth_user_id IS NULL AND payload->>'title'='CI reviewed publication'
   AND payload->'public_visible'='false'::jsonb AND payload->>'verification_status'='unverified'
   AND payload->>'private_contact'='fixture-hidden')
 THEN RAISE EXCEPTION 'Withdrawn publication or source metadata missing'; END IF;
END $$;
DO $$ BEGIN
 IF (SELECT count(*) FROM atlas_app.private_pilot_drafts)<>2
 OR NOT EXISTS(SELECT 1 FROM atlas_app.private_pilot_drafts WHERE owner_auth_user_id='fixture-admin' AND kind='EfficiencyPilot' AND revision=2 AND payload->>'title'='CI efficiency updated' AND payload->>'status'='draft')
 OR NOT EXISTS(SELECT 1 FROM atlas_app.private_pilot_drafts WHERE owner_auth_user_id='fixture-admin' AND kind='FlexibleWorkPilot' AND revision=2 AND payload->>'title'='CI flexible updated' AND payload->'public_visible'='false'::jsonb)
 OR (SELECT count(*) FROM atlas_app.private_opportunities)<>1
 OR NOT EXISTS(SELECT 1 FROM atlas_app.private_opportunities o WHERE o.owner_auth_user_id='fixture-admin'
  AND o.input->>'title'='CI private opportunity' AND o.state->>'process_stage'='closed' AND o.revision=29
  AND jsonb_array_length(o.tasks)=11 AND NOT EXISTS(SELECT 1 FROM jsonb_array_elements(o.tasks) t WHERE t->>'status'<>'done'))
 OR EXISTS(SELECT 1 FROM atlas_app.private_certificate_notes)
 OR (SELECT count(*) FROM atlas_app.private_certificate_deletions WHERE owner_auth_user_id='fixture-member')<>1
 THEN RAISE EXCEPTION 'Browser mutation evidence incorrect'; END IF;
END $$;

-- Repeat these checks on both the original fixture and its restored backup.
DO $$ BEGIN
 IF EXISTS(SELECT 1 FROM atlas_app.company_document_quarantine)
 OR EXISTS(SELECT 1 FROM atlas_app.company_verification_evidence)
 OR (SELECT count(*) FROM atlas_app.company_document_withdrawals
     WHERE company_id='77890000-0000-4000-8000-000000000001'
     AND uploader_auth_user_id='fixture-member' AND document_type='vergi_levhasi')<>1
 THEN RAISE EXCEPTION 'Withdrawal, cleanup or quarantine isolation failed'; END IF;
END $$;
DO $$ BEGIN
 IF has_table_privilege('authenticated','atlas_app.private_pilot_drafts','SELECT')
 OR has_table_privilege('authenticated','atlas_app.private_certificate_notes','SELECT')
 OR has_table_privilege('authenticated','atlas_app.private_opportunities','SELECT')
 OR has_function_privilege('anonymous','atlas_app.admin_private_opportunity(text,uuid,uuid,integer,jsonb)','EXECUTE')
 OR has_function_privilege('anonymous','atlas_app.admin_private_pilot(text,text,uuid,uuid,integer,jsonb)','EXECUTE')
 OR has_function_privilege('anonymous','atlas_app.my_private_certificate_notes()','EXECUTE')
 THEN RAISE EXCEPTION 'Restored grants unsafe'; END IF;
 IF NOT EXISTS(SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='atlas_app' AND c.relname='private_pilot_drafts' AND c.relrowsecurity)
 OR NOT EXISTS(SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='atlas_app' AND c.relname='private_certificate_notes' AND c.relrowsecurity)
 OR NOT EXISTS(SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='atlas_app' AND c.relname='private_opportunities' AND c.relrowsecurity)
 THEN RAISE EXCEPTION 'Restored RLS unsafe'; END IF;
END $$;
BEGIN;
SET LOCAL ROLE authenticated;
SELECT set_config('atlas_test.user_id','fixture-admin-b',true);
DO $$ BEGIN
 IF atlas_app.admin_private_pilot('EfficiencyPilot','list') IS DISTINCT FROM '{"ok":true,"items":[]}'::jsonb
 OR atlas_app.admin_private_pilot('FlexibleWorkPilot','list') IS DISTINCT FROM '{"ok":true,"items":[]}'::jsonb
 OR atlas_app.admin_private_opportunity('list') IS DISTINCT FROM '{"ok":true,"items":[]}'::jsonb
 THEN RAISE EXCEPTION 'Restored isolation failed'; END IF;
END $$;
SELECT set_config('atlas_test.user_id','fixture-admin',true);
DO $$ BEGIN
 IF jsonb_array_length(atlas_app.admin_private_pilot('EfficiencyPilot','list')->'items')<>1
 OR jsonb_array_length(atlas_app.admin_private_pilot('FlexibleWorkPilot','list')->'items')<>1
 OR jsonb_array_length(atlas_app.admin_private_opportunity('list')->'items')<>1
 OR atlas_app.admin_private_opportunity('list')->'items'->0->>'process_stage'<>'closed'
 OR atlas_app.admin_private_opportunity('list')->'items'->0->'public_visible'<>'false'::jsonb
 THEN RAISE EXCEPTION 'Restored owner records unavailable'; END IF;
END $$;
ROLLBACK;

-- The same checks run again after restoring the disposable database.
DO $$ BEGIN
 IF (SELECT payload FROM atlas_app.entity_records WHERE id='77910000-0000-4000-8000-000000000001') IS DISTINCT FROM '{"title":"CI legal review","status":"in_review","priority":"critical","blocks_paid_operations":true,"notes":"fixture evidence"}'::jsonb
 OR (SELECT status FROM atlas_app.entity_records WHERE id='77910000-0000-4000-8000-000000000001') IS DISTINCT FROM 'pending'
 OR (SELECT count(*) FROM atlas_app.legal_review_stage_events)<>1
 OR NOT EXISTS(SELECT 1 FROM atlas_app.legal_review_stage_events WHERE task_id='77910000-0000-4000-8000-000000000001' AND actor_auth_user_id='fixture-admin' AND old_stage='todo' AND new_stage='in_review')
 OR has_table_privilege('authenticated','atlas_app.entity_records','UPDATE')
 OR has_table_privilege('authenticated','atlas_app.legal_review_stage_events','SELECT')
 OR has_function_privilege('anonymous','atlas_app.admin_set_legal_review_stage(uuid,timestamptz,text,boolean)','EXECUTE')
 THEN RAISE EXCEPTION 'Legal browser persistence, protected flags or audit evidence incorrect'; END IF;
END $$;
BEGIN;
SET LOCAL ROLE authenticated;
SELECT set_config('atlas_test.user_id','fixture-admin-b',true);
DO $$ BEGIN
 IF (SELECT count(*) FROM atlas_app.entity_records)<>1 OR EXISTS(SELECT 1 FROM atlas_app.entity_records WHERE id='77910000-0000-4000-8000-000000000001')
 THEN RAISE EXCEPTION 'Legal restored owner isolation failed'; END IF;
END $$;
SELECT set_config('atlas_test.user_id','fixture-member',true);
DO $$ BEGIN
 IF EXISTS(SELECT 1 FROM atlas_app.entity_records WHERE entity_type<>'Company') THEN RAISE EXCEPTION 'Legal restored member isolation failed'; END IF;
 IF (SELECT count(*) FROM atlas_app.entity_records)<>1 OR NOT EXISTS(SELECT 1 FROM atlas_app.entity_records WHERE id='77890000-0000-4000-8000-000000000001')
 THEN RAISE EXCEPTION 'First company owner isolation failed'; END IF;
END $$;
SELECT set_config('atlas_test.user_id','fixture-member-b',true);
DO $$ BEGIN
 IF (SELECT count(*) FROM atlas_app.entity_records)<>1 OR NOT EXISTS(SELECT 1 FROM atlas_app.entity_records WHERE id='77890000-0000-4000-8000-000000000002')
 THEN RAISE EXCEPTION 'Second company owner isolation failed'; END IF;
END $$;
SELECT set_config('atlas_test.user_id','fixture-admin',true);
DO $$ BEGIN
 IF (SELECT count(*) FROM atlas_app.entity_records)<>2 OR NOT EXISTS(SELECT 1 FROM atlas_app.entity_records WHERE id='77910000-0000-4000-8000-000000000001' AND payload->>'status'='in_review')
 THEN RAISE EXCEPTION 'Legal restored owner data missing'; END IF;
END $$;
ROLLBACK;

DO $$ BEGIN
 IF (SELECT count(*) FROM atlas_app.company_verification_returns)<>1
 OR NOT EXISTS(SELECT 1 FROM atlas_app.company_verification_returns r
  JOIN atlas_app.company_verification_intake i ON i.id=r.intake_id
  JOIN atlas_app.entity_records c ON i.company_id=c.id
  WHERE r.reviewer_id='fixture-admin' AND i.state='closed' AND c.status='draft'
   AND c.payload->>'verification_status'='pending' AND cardinality(r.missing_types)=3)
 OR has_table_privilege('authenticated','atlas_app.company_verification_returns','SELECT')
 OR has_function_privilege('anonymous','atlas_app.return_incomplete_verification(uuid,uuid,boolean)','EXECUTE')
 THEN RAISE EXCEPTION 'Correction receipt, state or grants incorrect'; END IF;
END $$;
