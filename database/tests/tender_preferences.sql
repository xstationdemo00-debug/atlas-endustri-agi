\set ON_ERROR_STOP on
\ir ../migrations/20261202_tender_preferences.sql
-- All company and auth rows here are disposable synthetic fixtures.
DO $$ BEGIN
 IF has_function_privilege('anonymous','atlas_app.my_tender_preferences(uuid,boolean,jsonb)','EXECUTE')
 THEN RAISE EXCEPTION 'Anonymous preference access'; END IF;
END $$;

CREATE TEMP TABLE preference_snapshot AS
SELECT id,payload,status,owner_auth_user_id FROM atlas_app.entity_records
WHERE id='50000000-0000-4000-8000-000000000001';

SET ROLE authenticated;
DO $$
DECLARE r jsonb; firm uuid:='50000000-0000-4000-8000-000000000001';
BEGIN
 PERFORM set_config('atlas_test.user_id','unverified',false);
 BEGIN PERFORM atlas_app.my_tender_preferences(); RAISE EXCEPTION 'Unverified account accessed preferences';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 PERFORM set_config('atlas_test.user_id','outsider',false);
 BEGIN PERFORM atlas_app.my_tender_preferences(firm,false,'[]'); RAISE EXCEPTION 'Other owner changed preferences';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 PERFORM set_config('atlas_test.user_id','owner',false);
 r:=atlas_app.my_tender_preferences();
 IF NOT EXISTS(SELECT 1 FROM jsonb_array_elements(r->'companies') c WHERE c->>'id'=firm::text)
 OR EXISTS(SELECT 1 FROM jsonb_array_elements(r->'companies') c WHERE c->>'id' IN
 ('50000000-0000-4000-8000-000000000002','50000000-0000-4000-8000-000000000004'))
 THEN RAISE EXCEPTION 'Preference list ownership/demo isolation failed'; END IF;
 IF EXISTS(SELECT 1 FROM jsonb_array_elements(r->'companies') c WHERE c ? 'owner_email' OR c ? 'payload')
 THEN RAISE EXCEPTION 'Unexpected private field'; END IF;
 BEGIN PERFORM atlas_app.my_tender_preferences(firm,true,'["bad tag"]'); RAISE EXCEPTION 'Invalid sector accepted';
 EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 BEGIN PERFORM atlas_app.my_tender_preferences(firm,true,'{"welding":true}'); RAISE EXCEPTION 'Object accepted';
 EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 BEGIN PERFORM atlas_app.my_tender_preferences('50000000-0000-4000-8000-000000000004',true,'[]'); RAISE EXCEPTION 'Demo changed';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 r:=atlas_app.my_tender_preferences(firm,false,'["welding","welding","piping"]');
 IF r->'opt_in' IS DISTINCT FROM 'false'::jsonb OR r->'sectors' IS DISTINCT FROM '["welding","piping"]'::jsonb
 THEN RAISE EXCEPTION 'Preference update or deduplication failed'; END IF;
 r:=atlas_app.tender_matches();
 IF EXISTS(SELECT 1 FROM jsonb_array_elements(r->'matches') m WHERE m->>'company_name'='Fixture manufacturer A')
 THEN RAISE EXCEPTION 'Opted-out company still matched'; END IF;
 r:=atlas_app.my_tender_preferences(firm,true,'["piping"]');
 IF r->'opt_in' IS DISTINCT FROM 'true'::jsonb THEN RAISE EXCEPTION 'Re-consent failed'; END IF;
END $$;
RESET ROLE;

DO $$ BEGIN
 IF EXISTS(SELECT 1 FROM atlas_app.entity_records c JOIN preference_snapshot s USING(id)
 WHERE c.payload IS DISTINCT FROM s.payload OR c.status IS DISTINCT FROM s.status OR c.owner_auth_user_id IS DISTINCT FROM s.owner_auth_user_id)
 THEN RAISE EXCEPTION 'Unrelated company fields changed'; END IF;
END $$;
