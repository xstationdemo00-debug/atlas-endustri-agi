CREATE SCHEMA IF NOT EXISTS atlas_app;
REVOKE ALL ON SCHEMA atlas_app FROM PUBLIC,anonymous;
CREATE FUNCTION atlas_app.current_member_role() RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,pg_temp AS $role$
 SELECT jsonb_build_object('role',CASE WHEN u.role='admin' THEN 'admin' ELSE 'member' END)
 FROM neon_auth."user" u WHERE u.id::text=auth.user_id() AND u."emailVerified" IS TRUE AND coalesce(u.banned,false)=false
$role$;
REVOKE ALL ON FUNCTION atlas_app.current_member_role() FROM PUBLIC, anonymous;
GRANT USAGE ON SCHEMA atlas_app TO authenticated;
GRANT EXECUTE ON FUNCTION atlas_app.current_member_role() TO authenticated;
CREATE TABLE atlas_app.entity_records(
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(), entity_type text NOT NULL,
 owner_auth_user_id text, status text NOT NULL DEFAULT 'draft',
 legacy_source_id text, is_demo boolean NOT NULL DEFAULT false,
 created_at timestamptz NOT NULL DEFAULT now(),updated_at timestamptz NOT NULL DEFAULT now(),
 payload jsonb NOT NULL CHECK(jsonb_typeof(payload)='object')
);
CREATE INDEX atlas_owner_idx ON atlas_app.entity_records(owner_auth_user_id,entity_type,created_at DESC);
ALTER TABLE atlas_app.entity_records ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON atlas_app.entity_records FROM PUBLIC, anonymous, authenticated;
CREATE POLICY atlas_owner_read ON atlas_app.entity_records FOR SELECT TO authenticated
 USING (owner_auth_user_id=auth.user_id() AND NOT is_demo AND legacy_source_id IS NULL
 AND atlas_app.current_member_role() IS NOT NULL
 AND (entity_type<>'LaunchComplianceTask' OR atlas_app.current_member_role()->>'role'='admin'));
CREATE POLICY atlas_owner_draft ON atlas_app.entity_records FOR INSERT TO authenticated WITH CHECK (
 owner_auth_user_id=auth.user_id() AND atlas_app.current_member_role() IS NOT NULL
 AND status='draft' AND NOT is_demo AND legacy_source_id IS NULL
 AND entity_type IN ('Project','Company','WorkRequest','Team','WorkerProfile')
 AND NOT payload ?| ARRAY['verification_status','payment_verified','verified','approved','is_admin','public_visible','verification_submitted_at']);
CREATE POLICY atlas_update_draft ON atlas_app.entity_records FOR UPDATE TO authenticated
 USING(owner_auth_user_id=auth.user_id() AND atlas_app.current_member_role() IS NOT NULL
 AND status='draft' AND NOT is_demo AND legacy_source_id IS NULL
 AND entity_type IN ('Project','Company','WorkRequest','Team','WorkerProfile')
 AND coalesce(payload->>'verification_status','pending')='pending')
 WITH CHECK(owner_auth_user_id=auth.user_id() AND status='draft' AND NOT is_demo AND legacy_source_id IS NULL
 AND coalesce(payload->>'verification_status','pending')='pending'
 AND NOT payload ?| ARRAY['payment_verified','verified','approved','is_admin','public_visible','verification_submitted_at']);
GRANT SELECT,INSERT(entity_type,owner_auth_user_id,payload),UPDATE(payload) ON atlas_app.entity_records TO authenticated;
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
CREATE VIEW atlas_app.incoming_offers WITH (security_barrier=true) AS
 SELECT o.id,o.created_at,o.updated_at,o.owner_auth_user_id,o.status,o.payload,w.owner_auth_user_id AS request_owner_auth_user_id
 FROM atlas_app.entity_records o JOIN atlas_app.entity_records w ON w.id::text=o.payload->>'work_request_id'
 WHERE o.entity_type='Offer' AND w.entity_type='WorkRequest' AND w.owner_auth_user_id=auth.user_id()
 AND o.payload->>'request_owner_auth_user_id'=w.owner_auth_user_id
 AND NOT o.is_demo AND NOT w.is_demo AND o.legacy_source_id IS NULL AND w.legacy_source_id IS NULL
 AND atlas_app.current_member_role() IS NOT NULL;
GRANT SELECT ON atlas_app.incoming_offers,atlas_app.published_work_requests TO authenticated;
