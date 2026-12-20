\set ON_ERROR_STOP on
\ir ../migrations/20261201_verified_partner_directory.sql

INSERT INTO atlas_app.entity_records (id,entity_type,owner_auth_user_id,status,legacy_source_id,is_demo,payload)
SELECT ('30000000-0000-4000-8000-' || lpad(n::text,12,'0'))::uuid,
       'Company','owner',status,legacy_source_id,is_demo,
       jsonb_build_object('name','Fixture Company ' || n, 'city','Ankara',
         'verification_status',verification, 'cooperation_opt_in',consent,
         'manufacturing_family','sheet_metal','capability_tags',jsonb_build_array('welding','unlisted'),
         'material_tags',jsonb_build_array('carbon_steel'), 'email','private@example.invalid')
FROM (VALUES
  (1,'approved',NULL,false,'verified','true'::jsonb),
  (2,'approved',NULL,false,'verified','false'::jsonb),
  (3,'approved',NULL,false,'verified','"true"'::jsonb),
  (4,'pending',NULL,false,'verified','true'::jsonb),
  (5,'approved',NULL,false,'pending','true'::jsonb),
  (6,'approved','legacy',false,'verified','true'::jsonb),
  (7,'approved',NULL,true,'verified','true'::jsonb)
) AS fixture(n,status,legacy_source_id,is_demo,verification,consent);

DO $$
BEGIN
  IF has_function_privilege('anonymous','atlas_app.verified_partner_directory()','EXECUTE')
  THEN RAISE EXCEPTION 'Anonymous role has directory access'; END IF;
END $$;

SET ROLE authenticated;
DO $$
DECLARE
  results jsonb;
  expected jsonb := '{"ok":true,"companies":[{
    "id":"30000000-0000-4000-8000-000000000001",
    "company_name":"Fixture Company 1","city":"Ankara",
    "manufacturing_family":"sheet_metal",
    "capability_tags":["welding"],"material_tags":["carbon_steel"]
  }]}'::jsonb;
BEGIN
  PERFORM set_config('atlas_test.user_id','unverified',false);
  BEGIN
    PERFORM atlas_app.verified_partner_directory();
    RAISE EXCEPTION 'Unverified user has directory access';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;

  PERFORM set_config('atlas_test.user_id','invitee',false);
  results := atlas_app.verified_partner_directory();
  IF results IS DISTINCT FROM expected
  THEN RAISE EXCEPTION 'Directory eligibility or field projection is incorrect'; END IF;
END $$;
RESET ROLE;
