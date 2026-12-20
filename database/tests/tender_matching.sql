\set ON_ERROR_STOP on
-- Disposable fixture only; the preceding tender_api test created a different view.
DROP VIEW atlas_app.published_tenders;
CREATE VIEW atlas_app.published_tenders AS
SELECT id::text AS id,
    "left"(payload ->> 'title'::text, 230) AS title,
    "left"(payload ->> 'buyer_name'::text, 150) AS buyer_name,
    "left"(payload ->> 'buyer_type'::text, 45) AS buyer_type,
    "left"(payload ->> 'opportunity_type'::text, 45) AS opportunity_type,
    "left"(payload ->> 'notice_reference'::text, 55) AS notice_reference,
    "left"(payload ->> 'city'::text, 80) AS city,
    "left"(payload ->> 'country'::text, 70) AS country,
    "left"(payload ->> 'industry'::text, 130) AS industry,
    "left"(payload ->> 'public_summary'::text, 600) AS public_summary,
    "left"(payload ->> 'source_platform'::text, 90) AS source_platform,
        CASE
            WHEN (payload ->> 'official_source_url'::text) ~ '^https://(ekap[.]kik[.]gov[.]tr|gaski[.]gov[.]tr|www[.]gaski[.]gov[.]tr|ted[.]europa[.]eu|www[.]ungm[.]org|ungm[.]org|ecepp[.]ebrd[.]com|projects[.]worldbank[.]org)/'::text THEN payload ->> 'official_source_url'::text
            WHEN (payload ->> 'source_url'::text) ~ '^https://(ekap[.]kik[.]gov[.]tr|gaski[.]gov[.]tr|www[.]gaski[.]gov[.]tr|ted[.]europa[.]eu|www[.]ungm[.]org|ungm[.]org|ecepp[.]ebrd[.]com|projects[.]worldbank[.]org)/'::text THEN payload ->> 'source_url'::text
            ELSE NULL::text
        END AS source_url,
    payload ->> 'deadline'::text AS deadline,
        CASE
            WHEN (payload ->> 'deadline_time'::text) ~ '^([01][0-9]|2[0-3]):[0-5][0-9]$'::text THEN payload ->> 'deadline_time'::text
            ELSE '23:59'::text
        END AS deadline_time,
    (((payload ->> 'deadline'::text) || 'T'::text) ||
        CASE
            WHEN (payload ->> 'deadline_time'::text) ~ '^([01][0-9]|2[0-3]):[0-5][0-9]$'::text THEN payload ->> 'deadline_time'::text
            ELSE '23:59'::text
        END) < to_char((now() AT TIME ZONE 'Europe/Istanbul'::text), 'YYYY-MM-DD"T"HH24:MI'::text) AS deadline_passed,
        CASE
            WHEN jsonb_typeof(payload -> 'required_capabilities'::text) = 'array'::text THEN payload -> 'required_capabilities'::text
            ELSE '[]'::jsonb
        END AS required_capabilities,
        CASE
            WHEN jsonb_typeof(payload -> 'related_sectors'::text) = 'array'::text THEN payload -> 'related_sectors'::text
            ELSE '[]'::jsonb
        END AS related_sectors,
    "left"(payload ->> 'publication_checked_at'::text, 35) AS publication_checked_at,
    (payload ->> 'verification_status'::text) = ANY (ARRAY['requirements_checked'::text, 'bid_eligible'::text]) AS qualification_checked
   FROM atlas_app.entity_records e
  WHERE entity_type = 'ProjectOpportunity'::text AND owner_auth_user_id IS NULL AND legacy_source_id IS NOT NULL AND is_demo = false AND (payload ->> 'public_visible'::text) = 'true'::text AND COALESCE(payload ->> 'verification_status'::text, 'unverified'::text) <> 'unverified'::text AND NULLIF(TRIM(BOTH FROM payload ->> 'notice_reference'::text), ''::text) IS NOT NULL AND (payload ->> 'deadline'::text) ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'::text AND ((payload ->> 'official_source_url'::text) ~ '^https://(ekap[.]kik[.]gov[.]tr|gaski[.]gov[.]tr|www[.]gaski[.]gov[.]tr|ted[.]europa[.]eu|www[.]ungm[.]org|ungm[.]org|ecepp[.]ebrd[.]com|projects[.]worldbank[.]org)/'::text OR (payload ->> 'source_url'::text) ~ '^https://(ekap[.]kik[.]gov[.]tr|gaski[.]gov[.]tr|www[.]gaski[.]gov[.]tr|ted[.]europa[.]eu|www[.]ungm[.]org|ungm[.]org|ecepp[.]ebrd[.]com|projects[.]worldbank[.]org)/'::text);
\ir ../migrations/20261201_tender_matching.sql

INSERT INTO neon_auth."user"(id,email,"emailVerified") VALUES ('admin','admin@example.invalid',true);

INSERT INTO atlas_app.entity_records(id,entity_type,owner_auth_user_id,status,is_demo,payload)
SELECT ('50000000-0000-4000-8000-'||lpad(n::text,12,'0'))::uuid,'Company',owner_id,
       'approved',demo,jsonb_build_object('name',name,'owner_email',email,
        'verification_status',verification,'tender_alert_opt_in',opt_in,'city','Ankara',
        'capability_tags',jsonb_build_array('welding','pipework','fabrication'),
        'tender_alert_interest_sectors',jsonb_build_array('piping'))
FROM (VALUES (1,'owner','owner@example.invalid','Fixture manufacturer A','verified',true,false),
 (2,'outsider','outsider@example.invalid','Fixture manufacturer B','verified',true,false),
 (3,'invitee','invitee@example.invalid','Fixture not verified','pending',true,false),
 (4,'owner','owner@example.invalid','Fixture demo','verified',true,true),
 (5,'owner','other@example.invalid','Fixture wrong owner email','verified',true,false),
 (6,'owner','owner@example.invalid','Fixture expired subscription','verified',true,false),
 (7,'owner','owner@example.invalid','Fixture opted out','verified',false,false)
) AS f(n,owner_id,email,name,verification,opt_in,demo);

INSERT INTO atlas_app.entity_records(entity_type,owner_auth_user_id,status,payload)
SELECT 'TenderAlertSubscription','admin','active',jsonb_build_object(
 'company_id','50000000-0000-4000-8000-'||lpad(n::text,12,'0'),
 'status','active','payment_verified',true,'payment_verified_at','2026-12-01T12:00:00Z',
 'valid_until',CASE WHEN n=6 THEN '2020-01-01' ELSE
 to_char(now() AT TIME ZONE 'Europe/Istanbul'+interval '1 year','YYYY-MM-DD') END)
FROM generate_series(1,7) AS f(n);

INSERT INTO atlas_app.entity_records(id,entity_type,owner_auth_user_id,legacy_source_id,status,is_demo,payload)
SELECT ('51000000-0000-4000-8000-'||lpad(n::text,12,'0'))::uuid,'ProjectOpportunity',NULL,'fixture-tender-'||n,
       'pending',demo,jsonb_build_object('title','Fixture opportunity '||n,
        'notice_reference','FIXTURE/'||n,'public_visible',visible,'verification_status',verification,
        'official_source_url',url,'deadline',CASE WHEN n=4 THEN '2020-01-01' WHEN n=7 THEN '9999-99-99'
          ELSE to_char(now() AT TIME ZONE 'Europe/Istanbul'+interval '1 year','YYYY-MM-DD') END,
        'city','Ankara','related_sectors',jsonb_build_array('piping'),'required_capabilities',jsonb_build_array('fabrication'))
FROM (VALUES (1,true,'source_checked',false,'https://ekap.kik.gov.tr/fixture'),
 (2,false,'source_checked',false,'https://ekap.kik.gov.tr/fixture'),
 (3,true,'unverified',false,'https://ekap.kik.gov.tr/fixture'),
 (4,true,'source_checked',false,'https://ekap.kik.gov.tr/fixture'),
 (5,true,'unknown',false,'https://ekap.kik.gov.tr/fixture'),
 (6,true,'source_checked',true,'https://ekap.kik.gov.tr/fixture'),
 (7,true,'source_checked',false,'https://ekap.kik.gov.tr/fixture'),
 (8,true,'source_checked',false,'https://example.invalid/fixture')
) AS f(n,visible,verification,demo,url);

DO $$
BEGIN
 IF has_function_privilege('anonymous','atlas_app.tender_matches(text,boolean)','EXECUTE')
 OR has_function_privilege('authenticated','atlas_app._tender_matches_for(text)','EXECUTE')
 OR has_function_privilege('authenticated','atlas_app._tender_pending_matches()','EXECUTE')
 THEN RAISE EXCEPTION 'Tender helper grants are unsafe'; END IF;
 IF atlas_app._tender_match_score(
  '{"capability_tags":["welding","pipework","fabrication"],"tender_alert_interest_sectors":["piping"],"city":"Ankara"}',
  '{"required_capabilities":["fabrication"],"related_sectors":["piping"],"city":"Ankara"}'
 ) IS DISTINCT FROM '{"score":100,"reasons":["fabrication, pipework, welding","Tercih edilen sektör: piping","Aynı şehir"]}'::jsonb
 THEN RAISE EXCEPTION 'Python reference score parity failed'; END IF;
 IF atlas_app._tender_match_score('{"capability_tags":"welding"}','{"related_sectors":["welding"]}') IS NOT NULL
 THEN RAISE EXCEPTION 'Malformed capabilities matched'; END IF;
 IF atlas_app._tender_match_score('{"capability_tags":["welding","welding"],"city":""}',
  '{"required_capabilities":["welding","welding"],"city":""}')->>'score' IS DISTINCT FROM '50'
 THEN RAISE EXCEPTION 'Duplicate tags or blank city inflated score'; END IF;
END $$;

SET ROLE authenticated;
DO $$
DECLARE r jsonb;
BEGIN
 PERFORM set_config('atlas_test.user_id','unverified',false);
 BEGIN
  PERFORM atlas_app.tender_matches();
  RAISE EXCEPTION 'Unverified member accessed matches';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 PERFORM set_config('atlas_test.user_id','owner',false);
 PERFORM set_config('atlas_test.member_role','{"role":"member"}',false);
 r:=atlas_app.tender_matches();
 IF r->>'eligible_companies' IS DISTINCT FROM '1' OR jsonb_array_length(r->'matches')<>1
    OR r->'matches'->0->>'company_name' IS DISTINCT FROM 'Fixture manufacturer A'
    OR r->'matches'->0->>'score' IS DISTINCT FROM '100'
    OR r->'matches'->0->>'notice_reference' IS DISTINCT FROM 'FIXTURE/1'
    OR (r->'matches'->0) ? 'owner_email'
 THEN RAISE EXCEPTION 'Member match isolation or projection failed: %',r; END IF;
 BEGIN
  PERFORM atlas_app.tender_matches('my',true);
  RAISE EXCEPTION 'Member dispatched alerts';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 BEGIN
  PERFORM atlas_app.tender_matches('admin',false);
  RAISE EXCEPTION 'Member accessed admin preview';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 PERFORM set_config('atlas_test.user_id','invitee',false);
 r:=atlas_app.tender_matches();
 IF r->>'status' IS DISTINCT FROM 'not_eligible' OR jsonb_array_length(r->'matches')<>0
 THEN RAISE EXCEPTION 'Unverified company matched'; END IF;
 PERFORM set_config('atlas_test.user_id','admin',false);
 PERFORM set_config('atlas_test.member_role','{"role":"admin"}',false);
 r:=atlas_app.tender_matches('admin',false);
 IF r->>'mode' IS DISTINCT FROM 'preview' OR r->>'pending_matches' IS DISTINCT FROM '2'
    OR r->>'active_tenders' IS DISTINCT FROM '1'
 THEN RAISE EXCEPTION 'Unexpected admin preview: %',r; END IF;
END $$;
RESET ROLE;

DO $$
BEGIN
 IF EXISTS(SELECT 1 FROM atlas_app.entity_records WHERE entity_type='TenderAlertDelivery')
 THEN RAISE EXCEPTION 'Preview wrote delivery records'; END IF;
END $$;

SET ROLE authenticated;
DO $$
DECLARE r jsonb;
BEGIN
 PERFORM set_config('atlas_test.user_id','admin',false);
 PERFORM set_config('atlas_test.member_role','{"role":"admin"}',false);
 r:=atlas_app.tender_matches('admin',true);
 IF r->>'created' IS DISTINCT FROM '2' OR r->>'remaining' IS DISTINCT FROM '0'
 THEN RAISE EXCEPTION 'Dispatch failed: %',r; END IF;
 r:=atlas_app.tender_matches('admin',true);
 IF r->>'created' IS DISTINCT FROM '0' OR r->>'remaining' IS DISTINCT FROM '0'
 THEN RAISE EXCEPTION 'Retry duplicated dispatch: %',r; END IF;
END $$;
RESET ROLE;

DO $$
BEGIN
 IF (SELECT count(*) FROM atlas_app.entity_records WHERE entity_type='TenderAlertDelivery')<>2
 OR EXISTS (SELECT 1 FROM atlas_app.entity_records WHERE entity_type='TenderAlertDelivery'
   AND (owner_auth_user_id<>'admin' OR payload->>'channel'<>'in_app'))
 OR (SELECT count(*) FROM atlas_app.entity_records WHERE entity_type='Notification'
   AND payload->>'title'='İmalatınıza uygun ihale araştırma kaydı' AND owner_auth_user_id IN ('owner','outsider'))<>2
 OR EXISTS (SELECT 1 FROM atlas_app.entity_records WHERE entity_type='Notification'
   AND payload->>'title'='İmalatınıza uygun ihale araştırma kaydı' AND owner_auth_user_id NOT IN ('owner','outsider'))
 THEN RAISE EXCEPTION 'Incorrect delivery count, ownership or channel'; END IF;
END $$;
