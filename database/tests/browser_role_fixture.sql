\set ON_ERROR_STOP on
CREATE ROLE anonymous NOLOGIN;
CREATE ROLE authenticated NOLOGIN;
CREATE SCHEMA auth;
CREATE SCHEMA atlas_app;
CREATE SCHEMA neon_auth;
CREATE TABLE neon_auth."user"(id text PRIMARY KEY,email text NOT NULL,"emailVerified" boolean NOT NULL,banned boolean NOT NULL DEFAULT false);
INSERT INTO neon_auth."user" VALUES
 ('fixture-admin','admin@example.invalid',true,false),
 ('fixture-admin-b','admin-b@example.invalid',true,false),
 ('fixture-member','member@example.invalid',true,false),
 ('fixture-member-b','member-b@example.invalid',true,false);
CREATE FUNCTION auth.user_id() RETURNS text LANGUAGE sql STABLE AS $$SELECT nullif(current_setting('atlas_test.user_id',true),'')$$;
CREATE FUNCTION atlas_app.current_member_role() RETURNS jsonb LANGUAGE sql STABLE AS $$
 SELECT jsonb_build_object('role',CASE WHEN auth.user_id() IN ('fixture-admin','fixture-admin-b') THEN 'admin' ELSE 'member' END)
$$;
GRANT USAGE ON SCHEMA atlas_app,auth TO authenticated;
REVOKE ALL ON FUNCTION atlas_app.current_member_role() FROM PUBLIC,anonymous;
GRANT EXECUTE ON FUNCTION atlas_app.current_member_role() TO authenticated;
\ir ../migrations/20261206_private_certificate_notes.sql
\ir ../migrations/20261206_private_certificate_delete.sql
\ir ../migrations/20261206_private_pilot_drafts.sql
\ir ../migrations/20261206_private_opportunity.sql

-- Only disposable browser fixture; no production schema or customer data.
CREATE TABLE atlas_app.entity_records(
 id uuid PRIMARY KEY, entity_type text NOT NULL, owner_auth_user_id text,
 status text NOT NULL, is_demo boolean NOT NULL DEFAULT false, legacy_source_id text,
 updated_at timestamptz NOT NULL DEFAULT now(), payload jsonb NOT NULL
);
ALTER TABLE atlas_app.entity_records ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON atlas_app.entity_records FROM PUBLIC,anonymous,authenticated;
GRANT SELECT ON atlas_app.entity_records TO authenticated;
CREATE POLICY fixture_legal_read ON atlas_app.entity_records FOR SELECT TO authenticated
 USING (entity_type='LaunchComplianceTask' AND owner_auth_user_id=auth.user_id()
 AND atlas_app.current_member_role()->>'role'='admin' AND is_demo IS FALSE AND legacy_source_id IS NULL);
INSERT INTO atlas_app.entity_records(id,entity_type,owner_auth_user_id,status,is_demo,legacy_source_id,updated_at,payload) VALUES
 ('77910000-0000-4000-8000-000000000001','LaunchComplianceTask','fixture-admin','pending',false,NULL,'2026-01-01 00:00:00+00','{"title":"CI legal review","status":"todo","priority":"critical","blocks_paid_operations":true,"notes":"fixture evidence"}'),
 ('77910000-0000-4000-8000-000000000002','LaunchComplianceTask','fixture-admin','pending',false,NULL,'2026-01-01 00:00:00+00','{"title":"CI terminal review","status":"done","priority":"critical","blocks_paid_operations":true}'),
 ('77910000-0000-4000-8000-000000000003','LaunchComplianceTask','fixture-admin-b','pending',false,NULL,'2026-01-01 00:00:00+00','{"title":"CI other legal review","status":"todo","priority":"critical","blocks_paid_operations":true}'),
 ('77910000-0000-4000-8000-000000000004','LaunchComplianceTask','fixture-admin','pending',true,NULL,'2026-01-01 00:00:00+00','{"title":"CI demo review","status":"todo"}'),
 ('77910000-0000-4000-8000-000000000005','LaunchComplianceTask','fixture-admin','pending',false,'fixture-legacy','2026-01-01 00:00:00+00','{"title":"CI legacy review","status":"todo"}');
\ir ../migrations/20261211_legal_review_stage.sql

\ir ../migrations/20261206_tender_publication.sql
INSERT INTO atlas_app.entity_records(id,entity_type,status,legacy_source_id,payload)
VALUES ('77880000-0000-4000-8000-000000000001','ProjectOpportunity','pending','ci-import',
 jsonb_build_object('notice_reference','2026/77555','title','CI publication',
 'public_summary','Synthetic tender summary for mobile publication checks.',
 'official_source_url','https://ekap.kik.gov.tr/fixture','deadline',to_char(current_date+30,'YYYY-MM-DD'),
 'deadline_time','15:30','private_contact','fixture-hidden','public_visible',false));

\ir ../migrations/20261202_company_verification_intake.sql
\ir ../migrations/20261202_company_verification_queue.sql
\ir ../migrations/20261204_company_document_quarantine.sql
\ir ../migrations/20261204_company_document_withdrawal.sql
\ir ../migrations/20261204_company_document_admin_queue.sql
INSERT INTO atlas_app.entity_records(id,entity_type,owner_auth_user_id,status,payload)
VALUES ('77890000-0000-4000-8000-000000000001','Company','fixture-member','draft','{"name":"CI synthetic company"}');

\ir ../migrations/20261220_company_verification_return.sql
-- Simulate an intake whose three evidence references no longer resolve.
INSERT INTO atlas_app.entity_records(id,entity_type,owner_auth_user_id,status,payload)
VALUES ('77890000-0000-4000-8000-000000000002','Company','fixture-member-b','draft',
 '{"name":"CI correction","city":"Ankara","verification_status":"in_review"}');
INSERT INTO atlas_app.company_verification_intake(id,company_id,requester_auth_user_id,evidence_ids)
VALUES ('77890000-0000-4000-8000-000000000003','77890000-0000-4000-8000-000000000002',
 'fixture-member-b',ARRAY[gen_random_uuid(),gen_random_uuid(),gen_random_uuid()]);

ALTER TABLE atlas_app.entity_records ADD COLUMN created_at timestamptz NOT NULL DEFAULT now();
CREATE POLICY fixture_company_read ON atlas_app.entity_records FOR SELECT TO authenticated
 USING (entity_type='Company' AND owner_auth_user_id=auth.user_id() AND is_demo IS FALSE
 AND legacy_source_id IS NULL);

\ir ../migrations/20261220_document_scan.sql
