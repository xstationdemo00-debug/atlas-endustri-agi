BEGIN;
CREATE TABLE IF NOT EXISTS atlas_app.private_pilot_drafts (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(), owner_auth_user_id text NOT NULL,
 kind text NOT NULL CHECK(kind IN ('EfficiencyPilot','FlexibleWorkPilot')),
 request_id uuid NOT NULL, initial_payload jsonb NOT NULL, payload jsonb NOT NULL,
 revision integer NOT NULL DEFAULT 1 CHECK(revision>0), created_at timestamptz NOT NULL DEFAULT now(),
 updated_at timestamptz NOT NULL DEFAULT now(), UNIQUE(owner_auth_user_id,kind,request_id)
);
ALTER TABLE atlas_app.private_pilot_drafts ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON atlas_app.private_pilot_drafts FROM PUBLIC,anonymous,authenticated;
CREATE OR REPLACE FUNCTION atlas_app.admin_private_pilot(
 p_kind text,p_action text,p_id uuid DEFAULT NULL,p_request_id uuid DEFAULT NULL,
 p_revision integer DEFAULT NULL,p_data jsonb DEFAULT '{}'::jsonb)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'pg_catalog','atlas_app','pg_temp' AS $function$
DECLARE actor text:=nullif(auth.user_id(),''); q atlas_app.private_pilot_drafts%ROWTYPE;
 k text; num numeric; clean jsonb; eligible boolean; rows jsonb;
BEGIN
 IF actor IS NULL OR NOT EXISTS(SELECT 1 FROM neon_auth."user" u WHERE u.id::text=actor AND u."emailVerified" IS TRUE AND coalesce(u.banned,false)=false)
 OR atlas_app.current_member_role()->>'role' IS DISTINCT FROM 'admin'
 THEN RAISE EXCEPTION 'Yönetici yetkisi gerekli.' USING ERRCODE='42501'; END IF;
 IF p_kind IS NULL OR p_kind NOT IN ('EfficiencyPilot','FlexibleWorkPilot') OR p_action IS NULL OR p_action NOT IN ('list','create','update') OR p_data IS NULL OR jsonb_typeof(p_data)<>'object'
 THEN RAISE EXCEPTION 'Geçersiz işlem.' USING ERRCODE='22023'; END IF;
 IF p_action='list' THEN
  IF p_id IS NOT NULL OR p_request_id IS NOT NULL OR p_revision IS NOT NULL OR p_data<>'{}'::jsonb THEN RAISE EXCEPTION 'Geçersiz liste isteği.' USING ERRCODE='22023'; END IF;
  SELECT coalesce(jsonb_agg(a.payload||jsonb_build_object('id',a.id,'revision',a.revision,'created_date',a.created_at,'updated_date',a.updated_at) ORDER BY a.created_at DESC,a.id),'[]'::jsonb) INTO rows
  FROM (SELECT * FROM atlas_app.private_pilot_drafts WHERE owner_auth_user_id=actor AND kind=p_kind ORDER BY created_at DESC,id LIMIT 100) a;
  RETURN jsonb_build_object('ok',true,'items',rows);
 END IF;
 IF p_kind='EfficiencyPilot' THEN
  IF NOT(p_data ?& ARRAY['title','scope','project_reference','region','review_note','employer_type','status','baseline_total_cost','actual_total_cost','planned_days','actual_days','worker_count','accepted_work_units','employer_share_pct','workers_share_pct','contractor_share_pct','atlas_share_pct','scope_verified','quality_accepted','hse_verified','wages_paid_verified','overtime_paid_verified','evidence_verified','agreement_verified','public_legal_clearance','is_demo']::text[]) OR p_data-ARRAY['title','scope','project_reference','region','review_note','employer_type','status','baseline_total_cost','actual_total_cost','planned_days','actual_days','worker_count','accepted_work_units','employer_share_pct','workers_share_pct','contractor_share_pct','atlas_share_pct','scope_verified','quality_accepted','hse_verified','wages_paid_verified','overtime_paid_verified','evidence_verified','agreement_verified','public_legal_clearance','is_demo']::text[]<>'{}'::jsonb THEN RAISE EXCEPTION 'Geçersiz alanlar.' USING ERRCODE='22023'; END IF;
 IF jsonb_typeof(p_data->'title')<>'string' OR char_length(p_data->>'title')>180 OR replace(p_data->>'title',E'\n','') ~ '[[:cntrl:]]' THEN RAISE EXCEPTION 'Geçersiz metin.' USING ERRCODE='22023'; END IF;
 IF jsonb_typeof(p_data->'scope')<>'string' OR char_length(p_data->>'scope')>2500 OR replace(p_data->>'scope',E'\n','') ~ '[[:cntrl:]]' THEN RAISE EXCEPTION 'Geçersiz metin.' USING ERRCODE='22023'; END IF;
 IF jsonb_typeof(p_data->'project_reference')<>'string' OR char_length(p_data->>'project_reference')>150 OR replace(p_data->>'project_reference',E'\n','') ~ '[[:cntrl:]]' THEN RAISE EXCEPTION 'Geçersiz metin.' USING ERRCODE='22023'; END IF;
 IF jsonb_typeof(p_data->'region')<>'string' OR char_length(p_data->>'region')>120 OR replace(p_data->>'region',E'\n','') ~ '[[:cntrl:]]' THEN RAISE EXCEPTION 'Geçersiz metin.' USING ERRCODE='22023'; END IF;
 IF jsonb_typeof(p_data->'review_note')<>'string' OR char_length(p_data->>'review_note')>2000 OR replace(p_data->>'review_note',E'\n','') ~ '[[:cntrl:]]' THEN RAISE EXCEPTION 'Geçersiz metin.' USING ERRCODE='22023'; END IF;
 IF jsonb_typeof(p_data->'employer_type')<>'string' OR (p_data->>'employer_type')<>ALL(ARRAY['private_company','public_institution']::text[]) THEN RAISE EXCEPTION 'Geçersiz seçenek.' USING ERRCODE='22023'; END IF;
 IF jsonb_typeof(p_data->'status')<>'string' OR (p_data->>'status')<>ALL(ARRAY['draft','review_pending']::text[]) THEN RAISE EXCEPTION 'Geçersiz seçenek.' USING ERRCODE='22023'; END IF;
 FOREACH k IN ARRAY ARRAY['scope_verified','quality_accepted','hse_verified','wages_paid_verified','overtime_paid_verified','evidence_verified','agreement_verified','public_legal_clearance','is_demo']::text[] LOOP
  IF jsonb_typeof(p_data->k)<>'boolean' THEN RAISE EXCEPTION 'Geçersiz kontrol.' USING ERRCODE='22023'; END IF;
 END LOOP;
 FOREACH k IN ARRAY ARRAY['baseline_total_cost','actual_total_cost','planned_days','actual_days','worker_count','accepted_work_units','employer_share_pct','workers_share_pct','contractor_share_pct','atlas_share_pct']::text[] LOOP
  IF jsonb_typeof(p_data->k)<>'number' THEN RAISE EXCEPTION 'Geçersiz sayı.' USING ERRCODE='22023'; END IF;
  num:=(p_data->>k)::numeric;
  IF num<0 OR num>1000000000000 OR (k=ANY(ARRAY['baseline_total_cost','actual_total_cost','planned_days','actual_days','worker_count']::text[]) AND num<=0)
   OR (k=ANY(ARRAY['worker_count']::text[]) AND trunc(num)<>num) OR (k=ANY(ARRAY['employer_share_pct','workers_share_pct','contractor_share_pct','atlas_share_pct']::text[]) AND num>100)
  THEN RAISE EXCEPTION 'Geçersiz sayı sınırı.' USING ERRCODE='22023'; END IF;
 END LOOP;
 IF abs((p_data->>'employer_share_pct')::numeric+(p_data->>'workers_share_pct')::numeric+(p_data->>'contractor_share_pct')::numeric+(p_data->>'atlas_share_pct')::numeric-100)>=0.001
 OR btrim(p_data->>'title')='' THEN RAISE EXCEPTION 'Başlık ve toplam yüzde 100 pay gerekli.' USING ERRCODE='22023'; END IF;
 eligible:=(p_data->>'baseline_total_cost')::numeric>(p_data->>'actual_total_cost')::numeric
  AND p_data->>'employer_type'='private_company' AND p_data->'is_demo'='false'::jsonb
  AND NOT EXISTS(SELECT 1 FROM unnest(ARRAY['scope_verified','quality_accepted','hse_verified','wages_paid_verified','overtime_paid_verified','evidence_verified','agreement_verified']::text[]) AS f(key) WHERE p_data->f.key IS DISTINCT FROM 'true'::jsonb);
 ELSE
  IF NOT(p_data ?& ARRAY['title','requesting_company','scope','output_definition','acceptance_criteria','required_skills','deadline_note','review_note','category','delivery_mode','legal_model','status','currency','created_from','estimated_hours','offered_gross_budget','tasks_quantity','approved_payer','work_scope_verified','budget_verified','payment_route_verified','contractual_model_reviewed','privacy_reviewed','complaint_route_defined','is_demo','public_visible']::text[]) OR p_data-ARRAY['title','requesting_company','scope','output_definition','acceptance_criteria','required_skills','deadline_note','review_note','category','delivery_mode','legal_model','status','currency','created_from','estimated_hours','offered_gross_budget','tasks_quantity','approved_payer','work_scope_verified','budget_verified','payment_route_verified','contractual_model_reviewed','privacy_reviewed','complaint_route_defined','is_demo','public_visible']::text[]<>'{}'::jsonb THEN RAISE EXCEPTION 'Geçersiz alanlar.' USING ERRCODE='22023'; END IF;
 IF jsonb_typeof(p_data->'title')<>'string' OR char_length(p_data->>'title')>160 OR replace(p_data->>'title',E'\n','') ~ '[[:cntrl:]]' THEN RAISE EXCEPTION 'Geçersiz metin.' USING ERRCODE='22023'; END IF;
 IF jsonb_typeof(p_data->'requesting_company')<>'string' OR char_length(p_data->>'requesting_company')>180 OR replace(p_data->>'requesting_company',E'\n','') ~ '[[:cntrl:]]' THEN RAISE EXCEPTION 'Geçersiz metin.' USING ERRCODE='22023'; END IF;
 IF jsonb_typeof(p_data->'scope')<>'string' OR char_length(p_data->>'scope')>2600 OR replace(p_data->>'scope',E'\n','') ~ '[[:cntrl:]]' THEN RAISE EXCEPTION 'Geçersiz metin.' USING ERRCODE='22023'; END IF;
 IF jsonb_typeof(p_data->'output_definition')<>'string' OR char_length(p_data->>'output_definition')>1600 OR replace(p_data->>'output_definition',E'\n','') ~ '[[:cntrl:]]' THEN RAISE EXCEPTION 'Geçersiz metin.' USING ERRCODE='22023'; END IF;
 IF jsonb_typeof(p_data->'acceptance_criteria')<>'string' OR char_length(p_data->>'acceptance_criteria')>1600 OR replace(p_data->>'acceptance_criteria',E'\n','') ~ '[[:cntrl:]]' THEN RAISE EXCEPTION 'Geçersiz metin.' USING ERRCODE='22023'; END IF;
 IF jsonb_typeof(p_data->'required_skills')<>'string' OR char_length(p_data->>'required_skills')>1600 OR replace(p_data->>'required_skills',E'\n','') ~ '[[:cntrl:]]' THEN RAISE EXCEPTION 'Geçersiz metin.' USING ERRCODE='22023'; END IF;
 IF jsonb_typeof(p_data->'deadline_note')<>'string' OR char_length(p_data->>'deadline_note')>500 OR replace(p_data->>'deadline_note',E'\n','') ~ '[[:cntrl:]]' THEN RAISE EXCEPTION 'Geçersiz metin.' USING ERRCODE='22023'; END IF;
 IF jsonb_typeof(p_data->'review_note')<>'string' OR char_length(p_data->>'review_note')>2000 OR replace(p_data->>'review_note',E'\n','') ~ '[[:cntrl:]]' THEN RAISE EXCEPTION 'Geçersiz metin.' USING ERRCODE='22023'; END IF;
 IF jsonb_typeof(p_data->'category')<>'string' OR (p_data->>'category')<>ALL(ARRAY['digital_catalog','document_formatting','supplier_research','technical_drawing','translation','remote_assistance','craft_production','other']::text[]) THEN RAISE EXCEPTION 'Geçersiz seçenek.' USING ERRCODE='22023'; END IF;
 IF jsonb_typeof(p_data->'delivery_mode')<>'string' OR (p_data->>'delivery_mode')<>ALL(ARRAY['mobile','computer','either','on_site']::text[]) THEN RAISE EXCEPTION 'Geçersiz seçenek.' USING ERRCODE='22023'; END IF;
 IF jsonb_typeof(p_data->'legal_model')<>'string' OR (p_data->>'legal_model')<>ALL(ARRAY['undetermined','independent_service','employment_partner']::text[]) THEN RAISE EXCEPTION 'Geçersiz seçenek.' USING ERRCODE='22023'; END IF;
 IF jsonb_typeof(p_data->'status')<>'string' OR (p_data->>'status')<>ALL(ARRAY['draft','review_pending']::text[]) THEN RAISE EXCEPTION 'Geçersiz seçenek.' USING ERRCODE='22023'; END IF;
 IF jsonb_typeof(p_data->'currency')<>'string' OR (p_data->>'currency')<>ALL(ARRAY['TRY']::text[]) THEN RAISE EXCEPTION 'Geçersiz seçenek.' USING ERRCODE='22023'; END IF;
 IF jsonb_typeof(p_data->'created_from')<>'string' OR (p_data->>'created_from')<>ALL(ARRAY['admin']::text[]) THEN RAISE EXCEPTION 'Geçersiz seçenek.' USING ERRCODE='22023'; END IF;
 FOREACH k IN ARRAY ARRAY['approved_payer','work_scope_verified','budget_verified','payment_route_verified','contractual_model_reviewed','privacy_reviewed','complaint_route_defined','is_demo','public_visible']::text[] LOOP
  IF jsonb_typeof(p_data->k)<>'boolean' THEN RAISE EXCEPTION 'Geçersiz kontrol.' USING ERRCODE='22023'; END IF;
 END LOOP;
 FOREACH k IN ARRAY ARRAY['estimated_hours','offered_gross_budget','tasks_quantity']::text[] LOOP
  IF jsonb_typeof(p_data->k)<>'number' THEN RAISE EXCEPTION 'Geçersiz sayı.' USING ERRCODE='22023'; END IF;
  num:=(p_data->>k)::numeric;
  IF num<0 OR num>1000000000000 OR (k=ANY(ARRAY['estimated_hours','offered_gross_budget','tasks_quantity']::text[]) AND num<=0)
   OR (k=ANY(ARRAY['tasks_quantity']::text[]) AND trunc(num)<>num) OR (k=ANY(ARRAY[]::text[]) AND num>100)
  THEN RAISE EXCEPTION 'Geçersiz sayı sınırı.' USING ERRCODE='22023'; END IF;
 END LOOP;
 IF p_data->'public_visible' IS DISTINCT FROM 'false'::jsonb OR EXISTS(SELECT 1 FROM unnest(ARRAY['title','scope','output_definition','acceptance_criteria']) AS f(key) WHERE btrim(p_data->>f.key)='')
 THEN RAISE EXCEPTION 'Özel taslak ve teslim koşulları gerekli.' USING ERRCODE='22023'; END IF;
 eligible:=p_data->>'legal_model'<>'undetermined' AND p_data->'is_demo'='false'::jsonb
  AND NOT EXISTS(SELECT 1 FROM unnest(ARRAY['approved_payer','work_scope_verified','budget_verified','payment_route_verified','contractual_model_reviewed','privacy_reviewed','complaint_route_defined']::text[]) AS f(key) WHERE p_data->f.key IS DISTINCT FROM 'true'::jsonb);
 END IF;
 -- Never approve payment, publish work, or certify legal compliance.
 clean:=p_data||jsonb_build_object('status',CASE WHEN eligible THEN 'review_pending' ELSE 'draft' END);
 IF p_action='create' THEN
  IF p_request_id IS NULL OR p_id IS NOT NULL OR p_revision IS NOT NULL THEN RAISE EXCEPTION 'İstek kimliği gerekli.' USING ERRCODE='22023'; END IF;
  PERFORM pg_advisory_xact_lock(20261206,934);
  SELECT * INTO q FROM atlas_app.private_pilot_drafts WHERE owner_auth_user_id=actor AND kind=p_kind AND request_id=p_request_id;
  IF FOUND THEN
   IF q.initial_payload IS DISTINCT FROM clean THEN RAISE EXCEPTION 'İstek kimliği farklı içerikle tekrar kullanılamaz.' USING ERRCODE='55000'; END IF;
   RETURN jsonb_build_object('ok',true,'id',q.id,'revision',q.revision,'changed',false);
  END IF;
  IF (SELECT count(*) FROM atlas_app.private_pilot_drafts WHERE owner_auth_user_id=actor AND kind=p_kind)>=100 OR (SELECT count(*) FROM atlas_app.private_pilot_drafts)>=2000 THEN RAISE EXCEPTION 'Kota dolu.' USING ERRCODE='54000'; END IF;
  INSERT INTO atlas_app.private_pilot_drafts(owner_auth_user_id,kind,request_id,initial_payload,payload)
  VALUES(actor,p_kind,p_request_id,clean,clean) RETURNING * INTO q;
 ELSE
  IF p_id IS NULL OR p_request_id IS NOT NULL OR p_revision IS NULL OR p_revision<1 THEN RAISE EXCEPTION 'Kayıt sürümü gerekli.' USING ERRCODE='22023'; END IF;
  SELECT * INTO q FROM atlas_app.private_pilot_drafts WHERE id=p_id AND owner_auth_user_id=actor AND kind=p_kind FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Kayıt bulunamadı veya erişim reddedildi.' USING ERRCODE='42501'; END IF;
  IF q.revision<>p_revision THEN RAISE EXCEPTION 'Kayıt değişmiş; yeniden yükleyin.' USING ERRCODE='40001'; END IF;
  IF q.payload=clean THEN RETURN jsonb_build_object('ok',true,'id',q.id,'revision',q.revision,'changed',false); END IF;
  UPDATE atlas_app.private_pilot_drafts SET payload=clean,revision=revision+1,updated_at=clock_timestamp() WHERE id=q.id RETURNING * INTO q;
 END IF;
 RETURN jsonb_build_object('ok',true,'id',q.id,'revision',q.revision,'changed',true);
END $function$;
REVOKE ALL ON FUNCTION atlas_app.admin_private_pilot(text,text,uuid,uuid,integer,jsonb) FROM PUBLIC,anonymous;
GRANT EXECUTE ON FUNCTION atlas_app.admin_private_pilot(text,text,uuid,uuid,integer,jsonb) TO authenticated;
COMMIT;
