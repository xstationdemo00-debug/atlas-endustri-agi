\set ON_ERROR_STOP on
\ir ../migrations/20261202_tender_subscriptions.sql
\ir ../migrations/20261202_tender_subscription_lifecycle.sql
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

BEGIN;
DO $$
DECLARE sub uuid;
BEGIN
 SELECT id INTO STRICT sub FROM atlas_app.entity_records WHERE entity_type='TenderAlertSubscription' AND payload->>'invoice_reference'='FIXTURE';
 PERFORM set_config('atlas_test.subscription_id',sub::text,true);
 IF NOT EXISTS (SELECT 1 FROM atlas_app._tender_eligible_companies('owner') WHERE company_id='50000000-0000-4000-8000-000000000006') THEN
  RAISE EXCEPTION 'Fixture not eligible before suspension'; END IF;
END $$;
SET LOCAL ROLE authenticated;
DO $$
DECLARE sub uuid:=current_setting('atlas_test.subscription_id')::uuid; r jsonb;
BEGIN
 PERFORM set_config('atlas_test.user_id','owner',true);
 PERFORM set_config('atlas_test.member_role','{"role":"member"}',true);
 BEGIN PERFORM atlas_app.admin_set_tender_subscription_status(sub,'suspended'); RAISE EXCEPTION 'Member changed subscription'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 PERFORM set_config('atlas_test.user_id','unverified',true);
 PERFORM set_config('atlas_test.member_role','{"role":"admin"}',true);
 BEGIN PERFORM atlas_app.admin_set_tender_subscription_status(sub,'suspended'); RAISE EXCEPTION 'Unverified admin changed subscription'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 PERFORM set_config('atlas_test.user_id','admin',true);
 BEGIN PERFORM atlas_app.admin_set_tender_subscription_status(sub,'active'); RAISE EXCEPTION 'Activation through lifecycle accepted'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 BEGIN PERFORM atlas_app.admin_set_tender_subscription_status('50000000-0000-4000-8000-000000000006','cancelled'); RAISE EXCEPTION 'Wrong entity type accepted'; EXCEPTION WHEN no_data_found THEN NULL; END;
 r:=atlas_app.admin_set_tender_subscription_status(sub,'suspended');
 IF r->>'status' IS DISTINCT FROM 'suspended' OR r->'changed' IS DISTINCT FROM 'true'::jsonb THEN RAISE EXCEPTION 'Suspension failed'; END IF;
 r:=atlas_app.admin_set_tender_subscription_status(sub,'suspended');
 IF r->'changed' IS DISTINCT FROM 'false'::jsonb THEN RAISE EXCEPTION 'Suspension not idempotent'; END IF;
END $$;
RESET ROLE;
DO $$
DECLARE sub uuid:=current_setting('atlas_test.subscription_id')::uuid;
BEGIN
 IF has_function_privilege('anonymous','atlas_app.admin_set_tender_subscription_status(uuid,text)','EXECUTE') THEN
  RAISE EXCEPTION 'Anonymous lifecycle access'; END IF;
 IF EXISTS (SELECT 1 FROM atlas_app._tender_eligible_companies('owner') WHERE company_id='50000000-0000-4000-8000-000000000006') THEN
  RAISE EXCEPTION 'Suspended subscription still eligible'; END IF;
 IF NOT EXISTS (SELECT 1 FROM atlas_app.entity_records WHERE id=sub AND payload->>'status'='suspended'
  AND payload->'payment_verified'='true'::jsonb AND payload->>'invoice_reference'='FIXTURE'
  AND payload->>'status_changed_by'='admin') THEN RAISE EXCEPTION 'Evidence or operator lost'; END IF;
END $$;
SET LOCAL ROLE authenticated;
DO $$
DECLARE sub uuid:=current_setting('atlas_test.subscription_id')::uuid; r jsonb;
BEGIN
 r:=atlas_app.admin_set_tender_subscription_status(sub,'cancelled');
 IF r->>'status' IS DISTINCT FROM 'cancelled' OR r->'changed' IS DISTINCT FROM 'true'::jsonb THEN RAISE EXCEPTION 'Cancellation failed'; END IF;
 r:=atlas_app.admin_set_tender_subscription_status(sub,'cancelled');
 IF r->'changed' IS DISTINCT FROM 'false'::jsonb THEN RAISE EXCEPTION 'Cancellation not idempotent'; END IF;
 BEGIN PERFORM atlas_app.admin_set_tender_subscription_status(sub,'suspended'); RAISE EXCEPTION 'Cancelled subscription moved back'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
END $$;
RESET ROLE;
DO $$ BEGIN
 IF EXISTS (SELECT 1 FROM atlas_app._tender_eligible_companies('owner') WHERE company_id='50000000-0000-4000-8000-000000000006')
 THEN RAISE EXCEPTION 'Cancelled subscription still eligible'; END IF;
END $$;
ROLLBACK;
