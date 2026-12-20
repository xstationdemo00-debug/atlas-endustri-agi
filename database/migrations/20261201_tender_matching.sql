-- Candidate only: authenticated tender matching and transactional in-app dispatch.
-- The public tender view remains the authoritative publication boundary.
BEGIN;

CREATE OR REPLACE FUNCTION atlas_app._tender_text_tags(p_value jsonb)
RETURNS text[] LANGUAGE sql IMMUTABLE
SET search_path TO 'pg_catalog', 'atlas_app', 'pg_temp'
AS $function$
  SELECT coalesce(array_agg(tag ORDER BY first_position),ARRAY[]::text[])
  FROM (
    SELECT value #>> '{}' AS tag,min(ord) AS first_position
    FROM jsonb_array_elements(CASE WHEN jsonb_typeof(p_value)='array'
         THEN p_value ELSE '[]'::jsonb END) WITH ORDINALITY AS items(value,ord)
    WHERE jsonb_typeof(value)='string' AND value #>> '{}' <> ''
    GROUP BY value #>> '{}'
  ) AS tags
$function$;

CREATE OR REPLACE FUNCTION atlas_app._tender_match_score(p_company jsonb,p_tender jsonb)
RETURNS jsonb LANGUAGE plpgsql IMMUTABLE
SET search_path TO 'pg_catalog', 'atlas_app', 'pg_temp'
AS $function$
DECLARE
  own text[] := atlas_app._tender_text_tags(p_company->'capability_tags');
  interests text[] := atlas_app._tender_text_tags(p_company->'tender_alert_interest_sectors');
  sectors text[] := atlas_app._tender_text_tags(p_tender->'related_sectors');
  required text[] := atlas_app._tender_text_tags(p_tender->'required_capabilities');
  common text[] := ARRAY[]::text[];
  preferred text[] := ARRAY[]::text[];
  reasons text[];
  mapped text[];
  sector text;
  tag text;
  same_city boolean := coalesce(nullif(btrim(p_company->>'city'),'') IS NOT NULL
    AND p_company->>'city'=p_tender->>'city',false);
  score integer;
BEGIN
  FOREACH sector IN ARRAY sectors LOOP
    mapped := CASE sector
      WHEN 'piping' THEN ARRAY['pipework','welding']
      WHEN 'welding' THEN ARRAY['welding']
      WHEN 'machining' THEN ARRAY['machining']
      WHEN 'mechanical_installation' THEN ARRAY['assembly','pipework']
      WHEN 'industrial_maintenance' THEN ARRAY['welding','assembly','machining']
      WHEN 'coating' THEN ARRAY['coating']
      WHEN 'structural_steel' THEN ARRAY['structural_steel','welding','fabrication']
      WHEN 'industrial_equipment' THEN ARRAY['fabrication','assembly','machining']
      WHEN 'material_supply' THEN ARRAY['material_supply']
      WHEN 'construction' THEN ARRAY['structural_steel','fabrication']
      ELSE ARRAY[]::text[] END;
    FOREACH tag IN ARRAY mapped LOOP
      IF array_position(required,tag) IS NULL THEN required := array_append(required,tag); END IF;
    END LOOP;
    IF sector=ANY(interests) THEN preferred := array_append(preferred,sector); END IF;
  END LOOP;
  FOREACH tag IN ARRAY required LOOP
    IF tag=ANY(own) THEN common := array_append(common,tag); END IF;
  END LOOP;
  IF cardinality(common)=0 THEN RETURN NULL; END IF;
  score := least(100,35+least(3,cardinality(common))*15
    + CASE WHEN cardinality(preferred)>0 THEN 10 ELSE 0 END
    + CASE WHEN same_city THEN 10 ELSE 0 END);
  reasons := ARRAY[array_to_string(common,', ')];
  IF cardinality(preferred)>0 THEN
    reasons := array_append(reasons,'Tercih edilen sektör: '||array_to_string(preferred,', '));
  END IF;
  IF same_city THEN reasons := array_append(reasons,'Aynı şehir'); END IF;
  RETURN jsonb_build_object('score',score,'reasons',to_jsonb(reasons));
END
$function$;

CREATE OR REPLACE FUNCTION atlas_app._tender_eligible_companies(p_member_id text)
RETURNS TABLE(company_id uuid,owner_id text,owner_email text,company_name text,company_payload jsonb)
LANGUAGE sql STABLE
SET search_path TO 'pg_catalog', 'atlas_app', 'pg_temp'
AS $function$
 SELECT c.id,c.owner_auth_user_id,lower(btrim(u.email)),left(c.payload->>'name',160),c.payload
 FROM atlas_app.entity_records c JOIN neon_auth."user" u ON u.id::text=c.owner_auth_user_id
 WHERE c.entity_type='Company' AND c.status='approved' AND c.is_demo IS FALSE
   AND c.legacy_source_id IS NULL AND c.owner_auth_user_id IS NOT NULL
   AND (p_member_id IS NULL OR c.owner_auth_user_id=p_member_id)
   AND u."emailVerified" IS TRUE AND coalesce(u.banned,false)=false
   AND nullif(btrim(u.email),'') IS NOT NULL
   AND lower(btrim(c.payload->>'owner_email'))=lower(btrim(u.email))
   AND nullif(btrim(c.payload->>'name'),'') IS NOT NULL
   AND c.payload->>'verification_status'='verified'
   AND c.payload->'tender_alert_opt_in'='true'::jsonb
   AND EXISTS (
     SELECT 1 FROM atlas_app.entity_records s
     WHERE s.entity_type='TenderAlertSubscription' AND s.status='active'
       AND s.is_demo IS FALSE AND s.legacy_source_id IS NULL AND s.owner_auth_user_id IS NOT NULL
       AND s.payload->>'company_id'=c.id::text AND s.payload->>'status'='active'
       AND s.payload->'payment_verified'='true'::jsonb
       AND jsonb_typeof(s.payload->'payment_verified_at')='string'
       AND nullif(btrim(s.payload->>'payment_verified_at'),'') IS NOT NULL
       AND jsonb_typeof(s.payload->'valid_until')='string'
       AND s.payload->>'valid_until' ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
       AND pg_input_is_valid(s.payload->>'valid_until','date')
       AND s.payload->>'valid_until'>=to_char(now() AT TIME ZONE 'Europe/Istanbul','YYYY-MM-DD')
   )
$function$;

CREATE OR REPLACE FUNCTION atlas_app._tender_public_candidates()
RETURNS TABLE(opportunity_id text,notice_reference text,title text,deadline text,city text,source_url text,tender_payload jsonb)
LANGUAGE sql STABLE
SET search_path TO 'pg_catalog', 'atlas_app', 'pg_temp'
AS $function$
 SELECT p.id,p.notice_reference,p.title,p.deadline,p.city,p.source_url,
   jsonb_build_object('city',p.city,'required_capabilities',p.required_capabilities,'related_sectors',p.related_sectors)
 FROM atlas_app.published_tenders p
 JOIN atlas_app.entity_records e ON e.id::text=p.id AND e.entity_type='ProjectOpportunity'
 WHERE e.is_demo IS FALSE AND e.payload->'public_visible'='true'::jsonb
   AND e.payload->>'verification_status' IN ('source_checked','requirements_checked','bid_eligible')
   AND nullif(btrim(p.notice_reference),'') IS NOT NULL
   AND p.deadline ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
   AND pg_input_is_valid(p.deadline,'date')
   AND p.deadline>=to_char(now() AT TIME ZONE 'Europe/Istanbul','YYYY-MM-DD')
   AND p.deadline_passed IS FALSE AND p.source_url IS NOT NULL
$function$;

CREATE OR REPLACE FUNCTION atlas_app._tender_matches_for(p_member_id text)
RETURNS TABLE(company_id uuid,owner_id text,owner_email text,company_name text,opportunity_id text,
 notice_reference text,title text,deadline text,city text,score integer,reasons jsonb,source_url text)
LANGUAGE sql STABLE
SET search_path TO 'pg_catalog', 'atlas_app', 'pg_temp'
AS $function$
 SELECT c.company_id,c.owner_id,c.owner_email,c.company_name,p.opportunity_id,p.notice_reference,
        p.title,p.deadline,p.city,(m.result->>'score')::integer,m.result->'reasons',p.source_url
 FROM atlas_app._tender_eligible_companies(p_member_id) c
 CROSS JOIN atlas_app._tender_public_candidates() p
 CROSS JOIN LATERAL (SELECT atlas_app._tender_match_score(c.company_payload,p.tender_payload) AS result) m
 WHERE m.result IS NOT NULL
$function$;

CREATE OR REPLACE FUNCTION atlas_app._tender_pending_matches()
RETURNS TABLE(company_id uuid,owner_id text,owner_email text,company_name text,opportunity_id text,
 notice_reference text,title text,deadline text,city text,score integer,reasons jsonb,source_url text)
LANGUAGE sql STABLE
SET search_path TO 'pg_catalog', 'atlas_app', 'pg_temp'
AS $function$
 SELECT m.* FROM atlas_app._tender_matches_for(NULL) m
 WHERE NOT EXISTS (
   SELECT 1 FROM atlas_app.entity_records d
   WHERE d.entity_type='TenderAlertDelivery' AND d.is_demo IS FALSE
     AND d.legacy_source_id IS NULL
     AND d.payload->>'status'='delivered'
     AND d.payload->>'delivery_key'=(m.company_id::text||':'||m.opportunity_id||':in_app')
 )
$function$;

CREATE UNIQUE INDEX IF NOT EXISTS atlas_tender_delivery_key_uniq
 ON atlas_app.entity_records ((payload->>'delivery_key'))
 WHERE entity_type='TenderAlertDelivery' AND is_demo=false AND legacy_source_id IS NULL
   AND payload->>'status'='delivered' AND payload->>'delivery_key' IS NOT NULL;

CREATE OR REPLACE FUNCTION atlas_app.tender_matches(p_scope text DEFAULT 'my',p_confirm_delivery boolean DEFAULT false)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'pg_catalog', 'atlas_app', 'pg_temp'
AS $function$
DECLARE
  member_id text := nullif(auth.user_id(),'');
  matches jsonb;
  eligible integer;
  verified integer;
  active_tenders integer;
  pending integer;
  sent_count integer := 0;
  candidate record;
  delivery_id uuid;
  delivery_key text;
BEGIN
  IF member_id IS NULL OR NOT EXISTS (
    SELECT 1 FROM neon_auth."user" WHERE id::text=member_id
    AND "emailVerified" IS TRUE AND coalesce(banned,false)=false
  ) THEN RAISE EXCEPTION 'Doğrulanmış hesap gerekli.' USING ERRCODE='42501'; END IF;
  IF p_scope IS NULL OR p_scope NOT IN ('my','admin')
  THEN RAISE EXCEPTION 'Geçersiz işlem.' USING ERRCODE='22023'; END IF;

  IF p_scope='my' THEN
    IF p_confirm_delivery IS TRUE THEN
      RAISE EXCEPTION 'Üye bildirim gönderemez.' USING ERRCODE='42501';
    END IF;
    SELECT count(*) INTO eligible FROM atlas_app._tender_eligible_companies(member_id);
    SELECT count(*) INTO verified FROM atlas_app.entity_records c
      WHERE c.entity_type='Company' AND c.owner_auth_user_id=member_id AND c.status='approved'
      AND c.is_demo IS FALSE AND c.legacy_source_id IS NULL AND c.payload->>'verification_status'='verified';
    SELECT coalesce(jsonb_agg(jsonb_build_object(
        'id',m.opportunity_id,'notice_reference',m.notice_reference,'title',m.title,
        'deadline',m.deadline,'city',m.city,'company_name',m.company_name,
        'score',m.score,'reasons',m.reasons,'source_url',m.source_url
      ) ORDER BY m.score DESC,m.deadline,m.company_id,m.opportunity_id),'[]'::jsonb)
    INTO matches FROM (
      SELECT * FROM atlas_app._tender_matches_for(member_id)
      ORDER BY score DESC,deadline,company_id,opportunity_id LIMIT 40
    ) m;
    RETURN jsonb_build_object('ok',true,'matches',matches,'eligible_companies',eligible,
      'verified_companies',verified,'status',CASE WHEN eligible>0 THEN 'active' ELSE 'not_eligible' END,
      'notice','Bu eşleşmeler teknik ön araştırmadır; katılım, teklif ve iş ortaklığı garantisi değildir.');
  END IF;

  IF atlas_app.current_member_role()->>'role' IS DISTINCT FROM 'admin' THEN
    RAISE EXCEPTION 'Yönetici yetkisi gerekiyor.' USING ERRCODE='42501';
  END IF;
  SELECT count(*) INTO eligible FROM atlas_app._tender_eligible_companies(NULL);
  SELECT count(*) INTO active_tenders FROM atlas_app._tender_public_candidates();
  IF p_confirm_delivery IS DISTINCT FROM TRUE THEN
    SELECT count(*) INTO pending FROM atlas_app._tender_pending_matches();
    RETURN jsonb_build_object('ok',true,'mode','preview','eligible_companies',eligible,
      'active_tenders',active_tenders,'pending_matches',pending,
      'notice','Bu yalnız önizlemedir. Onay verilmedikçe bildirim çıkmaz.');
  END IF;

  FOR candidate IN SELECT * FROM atlas_app._tender_pending_matches()
                   ORDER BY score DESC,deadline,company_id,opportunity_id LIMIT 40 LOOP
    delivery_key := candidate.company_id::text||':'||candidate.opportunity_id||':in_app';
    delivery_id := NULL;
    -- Unique key serializes concurrent attempts. Delivery and notification share
    -- this transaction: neither can be committed without the other.
    INSERT INTO atlas_app.entity_records(entity_type,owner_auth_user_id,payload,status,is_demo)
    VALUES('TenderAlertDelivery',member_id,jsonb_build_object(
      'delivery_key',delivery_key,'company_id',candidate.company_id::text,'opportunity_id',candidate.opportunity_id,
      'member_email',candidate.owner_email,'channel','in_app','score',candidate.score,
      'reasons',candidate.reasons,'status','delivered','sent_at',now(),'is_demo',false),'active',false)
    ON CONFLICT DO NOTHING RETURNING id INTO delivery_id;
    IF delivery_id IS NOT NULL THEN
      INSERT INTO atlas_app.entity_records(entity_type,owner_auth_user_id,payload,status,is_demo)
      VALUES('Notification',candidate.owner_id,jsonb_build_object(
        'user_email',candidate.owner_email,'title','İmalatınıza uygun ihale araştırma kaydı',
        'body',left(candidate.notice_reference||' · '||coalesce(candidate.title,'İhale')
          ||' · Benzerlik: '||candidate.score::text||'/100. Resmî kaynağı kontrol edin.',600),
        'type','project','link','/ihaleler','is_read',false),'active',false);
      sent_count := sent_count+1;
    END IF;
  END LOOP;
  SELECT count(*) INTO pending FROM atlas_app._tender_pending_matches();
  RETURN jsonb_build_object('ok',true,'mode','delivery','eligible_companies',eligible,
    'created',sent_count,'failed',0,'remaining',pending,
    'notice','Yalnız uygulama içi bildirim. Harici mesaj gönderilmedi.');
END
$function$;

REVOKE ALL ON FUNCTION atlas_app._tender_text_tags(jsonb),
 atlas_app._tender_match_score(jsonb,jsonb),atlas_app._tender_eligible_companies(text),
 atlas_app._tender_public_candidates(),atlas_app._tender_matches_for(text),
 atlas_app._tender_pending_matches() FROM PUBLIC,anonymous,authenticated;
REVOKE ALL ON FUNCTION atlas_app.tender_matches(text,boolean) FROM PUBLIC,anonymous;
GRANT EXECUTE ON FUNCTION atlas_app.tender_matches(text,boolean) TO authenticated;
COMMIT;
