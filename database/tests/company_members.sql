\set ON_ERROR_STOP on

-- Reuse the auth stubs and disposable roles from support_access.sql.
CREATE TABLE atlas_app.entity_records (
  id uuid PRIMARY KEY,
  entity_type text NOT NULL,
  owner_auth_user_id text,
  status text NOT NULL,
  legacy_source_id text,
  is_demo boolean NOT NULL DEFAULT false,
  updated_at timestamptz NOT NULL DEFAULT now(),
  payload jsonb NOT NULL
);
\ir ../migrations/20261115_company_members.sql

INSERT INTO neon_auth."user" (id, email, "emailVerified") VALUES
  ('invitee', 'invitee@example.invalid', true),
  ('outsider', 'outsider@example.invalid', true);
INSERT INTO atlas_app.entity_records (id,entity_type,owner_auth_user_id,status,payload) VALUES
  ('10000000-0000-4000-8000-000000000001','Company','owner','approved',
    '{"name":"Test Company","verification_status":"verified","tax_number":"private-fixture"}');

DO $$
BEGIN
  IF has_function_privilege('anonymous','atlas_app.invite_company_member(uuid,text)','EXECUTE')
    OR has_table_privilege('authenticated','atlas_app.company_members','SELECT')
  THEN RAISE EXCEPTION 'Company invitations have direct access grants'; END IF;
END $$;

SET ROLE authenticated;
DO $$
DECLARE
  company uuid := '10000000-0000-4000-8000-000000000001';
  invitation uuid;
  result jsonb;
BEGIN
  PERFORM set_config('atlas_test.user_id','outsider',false);
  BEGIN
    PERFORM atlas_app.invite_company_member(company,'invitee@example.invalid');
    RAISE EXCEPTION 'Non-owner invitation unexpectedly succeeded';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;

  PERFORM set_config('atlas_test.user_id','owner',false);
  result := atlas_app.invite_company_member(company,' INVITEE@example.invalid ');
  invitation := (result->>'id')::uuid;
  IF invitation IS NULL OR result->>'status' IS DISTINCT FROM 'invited'
    OR jsonb_array_length(atlas_app.list_company_members(company)) <> 1
  THEN RAISE EXCEPTION 'Owner could not create and list the invitation'; END IF;

  PERFORM set_config('atlas_test.user_id','outsider',false);
  IF atlas_app.my_company_invitations() IS DISTINCT FROM '[]'::jsonb
  THEN RAISE EXCEPTION 'Unrelated user saw an invitation'; END IF;
  BEGIN
    PERFORM atlas_app.accept_company_invitation(invitation);
    RAISE EXCEPTION 'Unrelated user accepted the invitation';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;

  PERFORM set_config('atlas_test.user_id','invitee',false);
  result := atlas_app.my_company_invitations();
  IF jsonb_array_length(result) <> 1 OR result->0->>'id' IS DISTINCT FROM invitation::text
    OR (result->0->'company') ? 'tax_number'
  THEN RAISE EXCEPTION 'Invitation projection is incorrect'; END IF;

  PERFORM atlas_app.accept_company_invitation(invitation);
  result := atlas_app.accept_company_invitation(invitation);
  IF result->>'status' IS DISTINCT FROM 'active'
    OR result->>'company_id' IS DISTINCT FROM company::text
  THEN RAISE EXCEPTION 'Invitee cannot accept or retry acceptance'; END IF;

  BEGIN
    PERFORM atlas_app.list_company_members(company);
    RAISE EXCEPTION 'Member listed other members without owner access';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
END $$;
RESET ROLE;

\ir company_verification_intake.sql
\ir company_document_quarantine.sql
\ir company_document_withdrawal.sql
\ir company_document_admin_queue.sql
\ir tender_analysis_drafts.sql
\ir tender_analysis_draft_read.sql
\ir tender_draft_sources.sql
\ir tender_draft_technical_matches.sql
\ir tender_draft_technical_read.sql
\ir tender_draft_csv_compare.sql
\ir tender_draft_delete.sql
\ir private_certificate_notes.sql
\ir private_certificate_delete.sql
