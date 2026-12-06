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
