\set ON_ERROR_STOP on
-- Run after support_access, company_members, notification_read and directory tests
-- on the disposable PostgreSQL instance only.
ALTER TABLE atlas_app.entity_records ALTER COLUMN id SET DEFAULT gen_random_uuid();
ALTER TABLE atlas_app.entity_records ADD COLUMN created_at timestamptz NOT NULL DEFAULT now();
CREATE VIEW atlas_app.published_work_requests AS
SELECT w.id::text AS id,
    p.id::text AS project_id,
    p.payload ->> 'title'::text AS project_title,
    "left"(c.payload ->> 'name'::text, 160) AS company_name,
    "left"(w.payload ->> 'trade'::text, 100) AS trade,
    "left"(w.payload ->> 'city'::text, 100) AS city,
    "left"(w.payload ->> 'country'::text, 80) AS country,
    "left"(w.payload ->> 'description'::text, 1200) AS description,
        CASE
            WHEN (w.payload ->> 'headcount'::text) ~ '^[1-9][0-9]{0,3}$'::text THEN (w.payload ->> 'headcount'::text)::integer
            ELSE 0
        END AS headcount,
        CASE
            WHEN (w.payload ->> 'filled_count'::text) ~ '^[0-9]{1,4}$'::text THEN (w.payload ->> 'filled_count'::text)::integer
            ELSE 0
        END AS filled_count,
        CASE
            WHEN (w.payload ->> 'daily_rate'::text) ~ '^[0-9]{1,9}([.][0-9]{1,2})?$'::text THEN (w.payload ->> 'daily_rate'::text)::numeric
            ELSE NULL::numeric
        END AS daily_rate,
        CASE
            WHEN (w.payload ->> 'currency'::text) = ANY (ARRAY['TRY'::text, 'EUR'::text, 'USD'::text]) THEN w.payload ->> 'currency'::text
            ELSE 'TRY'::text
        END AS currency,
    "left"(w.payload ->> 'start_date'::text, 10) AS start_date,
    "left"(w.payload ->> 'end_date'::text, 10) AS end_date,
        CASE
            WHEN jsonb_typeof(w.payload -> 'certificates_required'::text) = 'array'::text THEN w.payload -> 'certificates_required'::text
            ELSE '[]'::jsonb
        END AS certificates_required,
    'open'::text AS status,
    w.created_at
   FROM atlas_app.entity_records w
     JOIN atlas_app.entity_records p ON p.id =
        CASE
            WHEN (w.payload ->> 'project_id'::text) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'::text THEN (w.payload ->> 'project_id'::text)::uuid
            ELSE NULL::uuid
        END
     JOIN atlas_app.entity_records c ON c.id =
        CASE
            WHEN (p.payload ->> 'company_id'::text) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'::text THEN (p.payload ->> 'company_id'::text)::uuid
            ELSE NULL::uuid
        END
  WHERE w.entity_type = 'WorkRequest'::text AND p.entity_type = 'Project'::text AND c.entity_type = 'Company'::text AND w.status = 'approved'::text AND p.status = 'approved'::text AND c.status = 'approved'::text AND ((w.payload ->> 'status'::text) = ANY (ARRAY['open'::text, 'matching'::text])) AND w.is_demo = false AND p.is_demo = false AND c.is_demo = false AND w.legacy_source_id IS NULL AND p.legacy_source_id IS NULL AND c.legacy_source_id IS NULL AND w.owner_auth_user_id IS NOT NULL AND w.owner_auth_user_id = p.owner_auth_user_id AND p.owner_auth_user_id = c.owner_auth_user_id;

\ir ../migrations/20261201_offer_workflows.sql

INSERT INTO atlas_app.entity_records (id,entity_type,owner_auth_user_id,status,payload) VALUES
 ('40000000-0000-4000-8000-000000000001','Company','owner','approved',
  '{"name":"Fixture employer","verification_status":"verified"}'),
 ('40000000-0000-4000-8000-000000000002','Project','owner','approved',
  '{"title":"Fixture project","company_id":"40000000-0000-4000-8000-000000000001"}'),
 ('40000000-0000-4000-8000-000000000003','WorkRequest','owner','approved',
  '{"project_id":"40000000-0000-4000-8000-000000000002","status":"open","currency":"TRY"}');

DO $$
BEGIN
 IF has_function_privilege('anonymous','atlas_app.submit_work_request_offer(uuid,numeric,text,text,integer,integer,text,uuid)','EXECUTE')
 OR has_function_privilege('anonymous','atlas_app.decide_work_request_offer(uuid,text)','EXECUTE')
 OR has_table_privilege('authenticated','atlas_app.offer_decision_events','INSERT')
 THEN RAISE EXCEPTION 'Offer grants are unsafe'; END IF;
END $$;

SET ROLE authenticated;
DO $$
DECLARE
 req uuid := '40000000-0000-4000-8000-000000000003';
 company uuid := '40000000-0000-4000-8000-000000000001';
 offer uuid;
 result jsonb;
BEGIN
 PERFORM set_config('atlas_test.user_id','unverified',false);
 BEGIN
  PERFORM atlas_app.submit_work_request_offer(req,5500,'Fixture worker');
  RAISE EXCEPTION 'Unverified offer allowed';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 PERFORM set_config('atlas_test.user_id','owner',false);
 BEGIN
  PERFORM atlas_app.submit_work_request_offer(req,5500,'Fixture employer');
  RAISE EXCEPTION 'Employer offered on own request';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 PERFORM set_config('atlas_test.user_id','invitee',false);
 BEGIN
  PERFORM atlas_app.submit_work_request_offer(req,5500,'Fixture worker','company',1,1,'',company);
  RAISE EXCEPTION 'Non-owner company offer allowed';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 BEGIN
  PERFORM atlas_app.submit_work_request_offer(req,5500,'Fixture worker','individual',1,1,'',company);
  RAISE EXCEPTION 'Individual spoofed company ID';
 EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 result := atlas_app.submit_work_request_offer(req,5500,'Fixture worker','individual',1,1);
 offer := (result->>'id')::uuid;
 IF offer IS NULL OR result->>'notification_status' IS DISTINCT FROM 'created'
 THEN RAISE EXCEPTION 'Valid offer not created'; END IF;
 BEGIN
  PERFORM atlas_app.submit_work_request_offer(req,5500,'Fixture worker','individual',1,1);
  RAISE EXCEPTION 'Duplicate offer allowed';
 EXCEPTION WHEN unique_violation THEN NULL; END;
 PERFORM set_config('atlas_test.user_id','outsider',false);
 BEGIN
  PERFORM atlas_app.decide_work_request_offer(offer,'shortlist');
  RAISE EXCEPTION 'Unrelated employer decision allowed';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 PERFORM set_config('atlas_test.user_id','owner',false);
 BEGIN
  PERFORM atlas_app.decide_work_request_offer(offer,'accept');
  RAISE EXCEPTION 'Acceptance without worker protections allowed';
 EXCEPTION WHEN check_violation THEN NULL; END;
 result := atlas_app.decide_work_request_offer(offer,'shortlist');
 IF result->>'status' IS DISTINCT FROM 'shortlisted'
 THEN RAISE EXCEPTION 'Shortlist failed'; END IF;
 result := atlas_app.decide_work_request_offer(offer,'shortlist');
 IF result->>'status' IS DISTINCT FROM 'shortlisted'
 THEN RAISE EXCEPTION 'Shortlist retry failed'; END IF;
 result := atlas_app.decide_work_request_offer(offer,'reject');
 IF result->>'status' IS DISTINCT FROM 'rejected'
 THEN RAISE EXCEPTION 'Rejection failed'; END IF;
END $$;
RESET ROLE;

DO $$
DECLARE offer uuid;
BEGIN
 SELECT id INTO STRICT offer FROM atlas_app.entity_records
 WHERE entity_type='Offer' AND payload->>'work_request_id'='40000000-0000-4000-8000-000000000003';
 IF (SELECT count(*) FROM atlas_app.entity_records WHERE entity_type='Notification'
       AND owner_auth_user_id='owner' AND payload->>'body' LIKE '%Ref:'||offer::text) <> 1
 THEN RAISE EXCEPTION 'Expected exactly one employer notification'; END IF;
 IF (SELECT count(*) FROM atlas_app.offer_decision_events WHERE offer_id=offer) <> 2
 THEN RAISE EXCEPTION 'Expected two non-duplicate decision events'; END IF;
 IF (SELECT count(*) FROM atlas_app.entity_records WHERE entity_type='Notification'
       AND owner_auth_user_id='invitee' AND payload->>'type'='offer'
       AND payload->>'body' LIKE 'Fixture project%') <> 2
 THEN RAISE EXCEPTION 'Expected exactly two applicant decision notifications'; END IF;
 IF EXISTS (SELECT 1 FROM atlas_app.entity_records WHERE entity_type='Notification'
       AND owner_auth_user_id NOT IN ('owner','invitee')
       AND payload->>'body' LIKE 'Fixture project%')
 THEN RAISE EXCEPTION 'Wrong notification recipient'; END IF;
END $$;
