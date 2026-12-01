\set ON_ERROR_STOP on
\ir ../migrations/20261202_tender_subscriptions.sql
SET ROLE authenticated;
DO $$
DECLARE r jsonb; firm uuid:='50000000-0000-4000-8000-000000000006'; expiry date:=(now() AT TIME ZONE 'Europe/Istanbul')::date+30;
BEGIN
 PERFORM set_config('atlas_test.user_id','owner',false);
 PERFORM set_config('atlas_test.member_role','{"role":"member"}',false);
 BEGIN PERFORM atlas_app.admin_tender_subscriptions(); RAISE EXCEPTION 'Member listed subscriptions'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 PERFORM set_config('atlas_test.user_id','admin',false);
 PERFORM set_config('atlas_test.member_role','{"role":"admin"}',false);
 r:=atlas_app.admin_tender_subscriptions();
 IF r->>'ok' IS DISTINCT FROM 'true' OR jsonb_array_length(r->'companies')=0 THEN RAISE EXCEPTION 'Admin list failed'; END IF;
 BEGIN PERFORM atlas_app.admin_tender_subscriptions(firm,'FIXTURE',expiry,false); RAISE EXCEPTION 'Unverified payment accepted'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 BEGIN PERFORM atlas_app.admin_tender_subscriptions(firm,' ',expiry,true); RAISE EXCEPTION 'Blank reference accepted'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 BEGIN PERFORM atlas_app.admin_tender_subscriptions(firm,'FIXTURE',expiry-60,true); RAISE EXCEPTION 'Expired date accepted'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 r:=atlas_app.admin_tender_subscriptions(firm,'FIXTURE',expiry,true);
 IF r->>'id' IS NULL THEN RAISE EXCEPTION 'Activation failed'; END IF;
 BEGIN PERFORM atlas_app.admin_tender_subscriptions(firm,'FIXTURE',expiry,true); RAISE EXCEPTION 'Duplicate activation'; EXCEPTION WHEN unique_violation THEN NULL; END;
END $$;
RESET ROLE;
DO $$ BEGIN
 IF has_function_privilege('anonymous','atlas_app.admin_tender_subscriptions(uuid,text,date,boolean)','EXECUTE') THEN RAISE EXCEPTION 'Anonymous access'; END IF;
END $$;
