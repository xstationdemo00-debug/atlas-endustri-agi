\set ON_ERROR_STOP on

-- Run against an empty disposable PostgreSQL database. The session settings
-- below stand in for the verified identity provided by Neon in production.
CREATE ROLE anonymous NOLOGIN;
CREATE ROLE authenticated NOLOGIN;
CREATE SCHEMA auth;
CREATE SCHEMA atlas_app;
CREATE SCHEMA neon_auth;

CREATE FUNCTION auth.user_id() RETURNS text LANGUAGE sql STABLE AS $$
  SELECT NULLIF(current_setting('atlas_test.user_id', true), '')
$$;
CREATE FUNCTION atlas_app.current_member_role() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT NULLIF(current_setting('atlas_test.member_role', true), '')::jsonb
$$;
CREATE TABLE neon_auth."user" (
  id text PRIMARY KEY,
  email text NOT NULL,
  "emailVerified" boolean NOT NULL,
  banned boolean NOT NULL DEFAULT false
);
GRANT USAGE ON SCHEMA auth TO authenticated;

\ir ../migrations/20261115_atlas_support_workflow.sql
\ir ../migrations/20261129_atlas_support_admin_role_guard.sql

INSERT INTO neon_auth."user" (id, email, "emailVerified") VALUES
  ('owner', 'owner@example.invalid', true),
  ('unverified', 'unverified@example.invalid', false);

DO $$
BEGIN
  IF has_function_privilege('anonymous', 'atlas_app.admin_list_support_tickets(integer)', 'EXECUTE')
    OR has_function_privilege('anonymous', 'atlas_app.admin_update_support_ticket(uuid,text,text,text,text)', 'EXECUTE')
  THEN RAISE EXCEPTION 'Anonymous role has support administration privileges'; END IF;
END $$;

SET ROLE authenticated;
DO $$
DECLARE
  scenario text[];
  ticket_id uuid;
  result jsonb;
BEGIN
  PERFORM set_config('atlas_test.user_id', 'unverified', false);
  BEGIN
    PERFORM atlas_app.submit_my_support_ticket('Test User', '', '', 'platform_help',
      'Support test', 'A synthetic description for the test.', false, true);
    RAISE EXCEPTION 'Unverified submit unexpectedly succeeded';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;

  PERFORM set_config('atlas_test.user_id', 'owner', false);
  result := atlas_app.submit_my_support_ticket('Test User', '', '', 'platform_help',
    'Support test', 'A synthetic description for the test.', false, true);
  ticket_id := (result->>'id')::uuid;
  IF ticket_id IS NULL OR (SELECT count(id) FROM atlas_app.support_tickets) <> 1
  THEN RAISE EXCEPTION 'Verified owner cannot submit and read their own ticket'; END IF;

  PERFORM set_config('atlas_test.user_id', 'other', false);
  IF EXISTS (SELECT id FROM atlas_app.support_tickets)
  THEN RAISE EXCEPTION 'Another member can read the ticket'; END IF;

  FOREACH scenario SLICE 1 IN ARRAY ARRAY[
    ARRAY['', '{"role":"admin"}'],
    ARRAY['other', ''],
    ARRAY['other', '{}'],
    ARRAY['other', '{"role":"member"}']
  ] LOOP
    PERFORM set_config('atlas_test.user_id', scenario[1], false);
    PERFORM set_config('atlas_test.member_role', scenario[2], false);
    BEGIN
      PERFORM atlas_app.admin_list_support_tickets(10);
      RAISE EXCEPTION 'Unauthorized listing unexpectedly succeeded';
    EXCEPTION WHEN insufficient_privilege THEN NULL;
    END;
    BEGIN
      PERFORM atlas_app.admin_update_support_ticket(ticket_id, 'resolved', 'normal', 'platform', '');
      RAISE EXCEPTION 'Unauthorized update unexpectedly succeeded';
    EXCEPTION WHEN insufficient_privilege THEN NULL;
    END;
  END LOOP;

  PERFORM set_config('atlas_test.user_id', 'admin', false);
  PERFORM set_config('atlas_test.member_role', '{"role":"admin"}', false);
  IF (SELECT count(*) FROM atlas_app.admin_list_support_tickets(10)) <> 1
  THEN RAISE EXCEPTION 'Admin cannot list the ticket'; END IF;
  result := atlas_app.admin_update_support_ticket(ticket_id, 'resolved', 'normal', 'platform', '');
  IF result->>'status' IS DISTINCT FROM 'resolved'
  THEN RAISE EXCEPTION 'Admin could not resolve ticket'; END IF;
END $$;
RESET ROLE;

DO $$
BEGIN
  IF (SELECT count(*) FROM atlas_app.support_ticket_events) <> 1 OR NOT EXISTS (
    SELECT 1 FROM atlas_app.support_ticket_events
    WHERE actor_auth_user_id='admin' AND old_status='new' AND new_status='resolved'
  ) THEN RAISE EXCEPTION 'Expected exactly one admin event for the status transition'; END IF;
END $$;
