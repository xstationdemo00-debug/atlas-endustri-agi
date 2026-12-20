\set ON_ERROR_STOP on
-- CI-only empty throwaway database. Roles have already been created by support_access.
CREATE SCHEMA auth;
CREATE SCHEMA neon_auth;
CREATE TABLE neon_auth."user"(id text PRIMARY KEY,email text,role text,"emailVerified" boolean,banned boolean);
CREATE FUNCTION auth.user_id() RETURNS text LANGUAGE sql STABLE AS $$ SELECT current_setting('atlas_test.uid',true) $$;
GRANT USAGE ON SCHEMA auth TO authenticated;
\ir ../test_bootstrap/base.sql
\ir ../migrations/20261115_atlas_support_workflow.sql
\ir ../migrations/20261129_atlas_support_admin_role_guard.sql
\ir ../migrations/20261115_company_members.sql
\ir ../migrations/20261202_company_verification_intake.sql
\ir ../migrations/20261202_company_verification_queue.sql
\ir ../migrations/20261202_company_verification_status.sql
\ir ../migrations/20261204_company_document_quarantine.sql
\ir ../migrations/20261204_company_document_withdrawal.sql
\ir ../migrations/20261204_company_document_admin_queue.sql
\ir ../migrations/20261204_tender_analysis_drafts.sql
\ir ../migrations/20261204_tender_analysis_draft_read.sql
\ir ../migrations/20261206_tender_draft_sources.sql
\ir ../migrations/20261206_tender_draft_technical_matches.sql
\ir ../migrations/20261206_tender_draft_technical_read.sql
\ir ../migrations/20261206_tender_draft_csv_compare.sql
\ir ../migrations/20261206_tender_draft_delete.sql
\ir ../migrations/20261206_private_certificate_notes.sql
\ir ../migrations/20261206_private_certificate_delete.sql
\ir ../migrations/20261115_notification_read.sql
\ir ../migrations/20261201_verified_partner_directory.sql
\ir ../migrations/20261201_offer_workflows.sql
\ir ../migrations/20261201_tender_matching.sql
\ir ../migrations/20261202_tender_subscriptions.sql
\ir ../migrations/20261202_tender_subscription_lifecycle.sql
\ir ../migrations/20261202_tender_preferences.sql
\ir ../migrations/20261206_tender_publication.sql
\ir ../migrations/20261206_private_opportunity.sql
\ir ../migrations/20261206_private_pilot_drafts.sql
\ir ../migrations/20261211_legal_review_stage.sql
\ir ../migrations/20261220_company_verification_return.sql
\ir ../migrations/20261220_document_scan.sql
\ir ../test_bootstrap/finish.sql
DO $$ BEGIN
 IF EXISTS(SELECT 1 FROM pg_class WHERE relnamespace='atlas_app'::regnamespace AND relkind='r' AND NOT relrowsecurity)
 OR EXISTS(SELECT 1 FROM pg_proc WHERE pronamespace='atlas_app'::regnamespace AND has_function_privilege('anonymous',oid,'EXECUTE'))
 THEN RAISE EXCEPTION 'Unsafe base grants'; END IF;
END $$;
INSERT INTO neon_auth."user" VALUES('first','first@example.invalid','user',true,false),('second','second@example.invalid','user',true,false),('blocked','blocked@example.invalid','admin',true,true);
SET ROLE authenticated;
SELECT set_config('atlas_test.uid','first',false);
INSERT INTO atlas_app.entity_records(entity_type,owner_auth_user_id,payload) VALUES('Company','first','{"name":"Example"}');
DO $$ BEGIN
 IF (SELECT count(*) FROM atlas_app.entity_records)<>1 THEN RAISE EXCEPTION 'Owner read failed'; END IF;
 BEGIN
 UPDATE atlas_app.entity_records SET payload='{"verification_status":"verified"}';
 RAISE EXCEPTION 'Self approval succeeded';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 PERFORM set_config('atlas_test.uid','second',true);
 IF EXISTS(SELECT 1 FROM atlas_app.entity_records) THEN RAISE EXCEPTION 'Second account saw private data'; END IF;
 PERFORM set_config('atlas_test.uid','blocked',true);
 IF atlas_app.current_member_role() IS NOT NULL THEN RAISE EXCEPTION 'Banned admin'; END IF;
END $$;
RESET ROLE;
