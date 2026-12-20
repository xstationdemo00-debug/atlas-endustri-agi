BEGIN;
CREATE TABLE IF NOT EXISTS atlas_app.private_opportunities (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(), owner_auth_user_id text NOT NULL,
 request_id uuid NOT NULL, input jsonb NOT NULL, state jsonb NOT NULL, tasks jsonb NOT NULL,
 revision integer NOT NULL DEFAULT 1 CHECK(revision>0), created_at timestamptz NOT NULL DEFAULT now(),
 UNIQUE(owner_auth_user_id,request_id)
);
ALTER TABLE atlas_app.private_opportunities ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON atlas_app.private_opportunities FROM PUBLIC,anonymous,authenticated;
CREATE OR REPLACE FUNCTION atlas_app.admin_private_opportunity(
 p_action text,p_id uuid DEFAULT NULL,p_request_id uuid DEFAULT NULL,p_revision integer DEFAULT NULL,p_data jsonb DEFAULT '{}'::jsonb)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'pg_catalog','atlas_app','pg_temp' AS $function$
DECLARE actor text:=nullif(auth.user_id(),''); q atlas_app.private_opportunities%ROWTYPE;
 normalized jsonb:='{}'; k text; v text; s jsonb; t jsonb; rows jsonb; idx integer; next_idx integer; task_no integer;
 phases text[]:=ARRAY['discovery','qualification','solution_design','proposal','contracting','mobilization','execution','acceptance','closed']; flags text[]:=ARRAY['procurement_eligibility_verified','commercial_entity_ready','counterparty_verified','written_agreement_verified','legal_review_verified','hse_qa_plan_verified','completion_accepted'];
BEGIN
 IF actor IS NULL OR NOT EXISTS(SELECT 1 FROM neon_auth."user" u WHERE u.id::text=actor AND u."emailVerified" IS TRUE AND coalesce(u.banned,false)=false)
 OR atlas_app.current_member_role()->>'role' IS DISTINCT FROM 'admin'
 THEN RAISE EXCEPTION 'Yönetici yetkisi gerekli.' USING ERRCODE='42501'; END IF;
 IF p_action IS NULL OR p_action NOT IN ('list','create','update','task','advance') OR p_data IS NULL OR jsonb_typeof(p_data)<>'object'
 THEN RAISE EXCEPTION 'Geçersiz işlem.' USING ERRCODE='22023'; END IF;
 IF p_action='list' THEN
  IF p_id IS NOT NULL OR p_request_id IS NOT NULL OR p_revision IS NOT NULL OR p_data<>'{}'::jsonb THEN RAISE EXCEPTION 'Geçersiz liste isteği.' USING ERRCODE='22023'; END IF;
  SELECT coalesce(jsonb_agg(a.input||a.state||jsonb_build_object('id',a.id,'revision',a.revision,'tasks',a.tasks,'public_visible',false,'is_demo',false) ORDER BY a.created_at DESC,a.id),'[]'::jsonb) INTO rows
  FROM (SELECT * FROM atlas_app.private_opportunities WHERE owner_auth_user_id=actor ORDER BY created_at DESC,id LIMIT 100) a;
  RETURN jsonb_build_object('ok',true,'items',rows);
 END IF;
 IF p_action='create' THEN
  IF p_id IS NOT NULL OR p_revision IS NOT NULL OR p_request_id IS NULL OR NOT(p_data ?& ARRAY['title','buyer_name','buyer_type','opportunity_type','source_platform','source_url','notice_reference','country','city','description','deadline','industry','solution_mode'])
   OR p_data-ARRAY['title','buyer_name','buyer_type','opportunity_type','source_platform','source_url','notice_reference','country','city','description','deadline','industry','solution_mode']<>'{}'::jsonb THEN RAISE EXCEPTION 'Geçersiz oluşturma alanları.' USING ERRCODE='22023'; END IF;
  FOREACH k IN ARRAY ARRAY['title','buyer_name','buyer_type','opportunity_type','source_platform','source_url','notice_reference','country','city','description','deadline','industry','solution_mode'] LOOP
   IF jsonb_typeof(p_data->k)<>'string' THEN RAISE EXCEPTION 'Geçersiz alan türü.' USING ERRCODE='22023'; END IF;
   v:=btrim(p_data->>k);
   IF char_length(v)>(CASE k WHEN 'title' THEN 230 WHEN 'buyer_name' THEN 150 WHEN 'buyer_type' THEN 45 WHEN 'opportunity_type' THEN 45 WHEN 'source_platform' THEN 90 WHEN 'source_url' THEN 2000 WHEN 'notice_reference' THEN 55 WHEN 'country' THEN 70 WHEN 'city' THEN 80 WHEN 'description' THEN 2000 WHEN 'deadline' THEN 10 WHEN 'industry' THEN 130 WHEN 'solution_mode' THEN 80 ELSE 0 END)
   OR replace(v,E'\n','') ~ '[[:cntrl:]]' OR (k<>'description' AND v ~ '[[:cntrl:]]') THEN RAISE EXCEPTION 'Geçersiz alan.' USING ERRCODE='22023'; END IF;
   normalized:=normalized||jsonb_build_object(k,v);
  END LOOP;
  IF normalized->>'title'='' OR normalized->>'source_platform'='' OR normalized->>'source_url' !~ '^https://[A-Za-z0-9][A-Za-z0-9.-]*[.][A-Za-z0-9]+(/[^[:space:]\\]*|[?][^[:space:]\\]*|)$'
   OR normalized->>'buyer_type'<>ALL(ARRAY['central_government','municipality','public_enterprise','private_company','international_institution','other']) OR normalized->>'opportunity_type'<>ALL(ARRAY['public_tender','private_rfq','market_intelligence','subcontract_package','direct_request']) OR normalized->>'solution_mode'<>ALL(ARRAY['undecided','research_consultancy','supplier_matching','subcontractor_package','licensed_staffing_partner','prime_contract_future'])
   OR (normalized->>'deadline'<>'' AND (normalized->>'deadline' !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' OR NOT pg_input_is_valid(normalized->>'deadline','date')))
  THEN RAISE EXCEPTION 'Başlık, kaynak veya tarih geçersiz.' USING ERRCODE='22023'; END IF;
  PERFORM pg_advisory_xact_lock(20261206,921);
  SELECT * INTO q FROM atlas_app.private_opportunities WHERE owner_auth_user_id=actor AND request_id=p_request_id;
  IF FOUND THEN
   IF q.input IS DISTINCT FROM normalized THEN RAISE EXCEPTION 'İstek kimliği farklı içerikle tekrar kullanılamaz.' USING ERRCODE='55000'; END IF;
   RETURN jsonb_build_object('ok',true,'id',q.id,'revision',q.revision,'changed',false);
  END IF;
  IF (SELECT count(*) FROM atlas_app.private_opportunities WHERE owner_auth_user_id=actor)>=100 OR (SELECT count(*) FROM atlas_app.private_opportunities)>=1000 THEN RAISE EXCEPTION 'Kota dolu.' USING ERRCODE='54000'; END IF;
  IF EXISTS(SELECT 1 FROM atlas_app.private_opportunities WHERE owner_auth_user_id=actor AND (input->>'source_url'=normalized->>'source_url' OR (normalized->>'notice_reference'<>'' AND input->>'notice_reference'=normalized->>'notice_reference' AND input->>'source_platform'=normalized->>'source_platform'))) THEN RAISE EXCEPTION 'Fırsat zaten kayıtlı.' USING ERRCODE='23505'; END IF;
  INSERT INTO atlas_app.private_opportunities(owner_auth_user_id,request_id,input,state,tasks)
  VALUES(actor,p_request_id,normalized,'{"process_stage":"discovery","verification_status":"unverified","bid_decision":"not_decided","procurement_eligibility_verified":false,"commercial_entity_ready":false,"counterparty_verified":false,"written_agreement_verified":false,"legal_review_verified":false,"hse_qa_plan_verified":false,"completion_accepted":false}'::jsonb,'[{"task_no":1,"phase":"discovery","title":"İlanın asıl kaynağını ve referansını doğrula","responsible_role":"platform","status":"todo"},{"task_no":2,"phase":"qualification","title":"Yeterlik, teknik şartname ve teminatı incele","responsible_role":"legal_finance","status":"todo"},{"task_no":3,"phase":"qualification","title":"Alt yüklenici ve İŞKUR/İSG mevzuatını değerlendir","responsible_role":"legal_finance","status":"todo"},{"task_no":4,"phase":"solution_design","title":"Benzer imalat/üretici araştırması yap","responsible_role":"platform","status":"todo"},{"task_no":5,"phase":"solution_design","title":"Malzeme, tedarik ve lojistik paketlerini karşılaştır","responsible_role":"supplier","status":"todo"},{"task_no":6,"phase":"proposal","title":"Teknik ve mali fizibiliteyle teklif kararı ver","responsible_role":"contractor","status":"todo"},{"task_no":7,"phase":"contracting","title":"Ticari temsil, sözleşme ve sigorta kontrolü","responsible_role":"legal_finance","status":"todo"},{"task_no":8,"phase":"mobilization","title":"İSG, kalite ve saha başlangıcını denetle","responsible_role":"hse","status":"todo"},{"task_no":9,"phase":"execution","title":"Kalite, maliyet ve iş programını izle","responsible_role":"quality","status":"todo"},{"task_no":10,"phase":"acceptance","title":"Teslim tutanağını ve kabulü doğrula","responsible_role":"quality","status":"todo"},{"task_no":11,"phase":"closed","title":"Hakediş, garanti ve tahsilat kapanışı","responsible_role":"legal_finance","status":"todo"}]'::jsonb) RETURNING * INTO q;
  RETURN jsonb_build_object('ok',true,'id',q.id,'revision',q.revision,'changed',true);
 END IF;
 IF p_id IS NULL OR p_request_id IS NOT NULL OR p_revision IS NULL OR p_revision<1 THEN RAISE EXCEPTION 'Kayıt sürümü gerekli.' USING ERRCODE='22023'; END IF;
 SELECT * INTO q FROM atlas_app.private_opportunities WHERE id=p_id AND owner_auth_user_id=actor FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Kayıt bulunamadı veya erişim reddedildi.' USING ERRCODE='42501'; END IF;
 IF q.revision<>p_revision THEN RAISE EXCEPTION 'Kayıt değişmiş; yeniden yükleyin.' USING ERRCODE='40001'; END IF;
 s:=q.state;t:=q.tasks;idx:=array_position(phases,s->>'process_stage');
 IF p_action='task' THEN
  IF NOT(p_data ?& ARRAY['task_no','status']) OR p_data-ARRAY['task_no','status']<>'{}'::jsonb OR jsonb_typeof(p_data->'task_no')<>'number' OR p_data->>'task_no' !~ '^([1-9]|10|11)$' OR jsonb_typeof(p_data->'status')<>'string' OR p_data->>'status' NOT IN ('todo','in_progress','blocked','done')
  THEN RAISE EXCEPTION 'Geçersiz kontrol maddesi.' USING ERRCODE='22023'; END IF;
  task_no:=(p_data->>'task_no')::integer;
  IF array_position(phases,t->(task_no-1)->>'phase')<idx AND p_data->>'status'<>'done' THEN RAISE EXCEPTION 'Tamamlanmış önceki aşama yeniden açılamaz.' USING ERRCODE='55000'; END IF;
  t:=jsonb_set(t,ARRAY[(task_no-1)::text,'status'],p_data->'status');
 ELSIF p_action='update' THEN
  IF (SELECT count(*) FROM jsonb_object_keys(p_data))<>1 THEN RAISE EXCEPTION 'Tek değişiklik gerekli.' USING ERRCODE='22023'; END IF;
  SELECT j.key,j.value#>>'{}' INTO k,v FROM jsonb_each(p_data) j;
  IF k='verification_status' THEN
   IF jsonb_typeof(p_data->k)<>'string' OR v NOT IN ('unverified','source_checked','requirements_checked','bid_eligible') OR (idx>1 AND v='unverified') THEN RAISE EXCEPTION 'Geçersiz kaynak kontrolü.' USING ERRCODE='22023'; END IF;
  ELSIF k='bid_decision' THEN
   IF jsonb_typeof(p_data->k)<>'string' OR v NOT IN ('not_decided','monitor','pursue','no_bid') OR (idx>=4 AND v<>'pursue') THEN RAISE EXCEPTION 'Geçersiz teklif kararı.' USING ERRCODE='22023'; END IF;
  ELSIF k='solution_mode' THEN
   IF jsonb_typeof(p_data->k)<>'string' OR v<>ALL(ARRAY['undecided','research_consultancy','supplier_matching','subcontractor_package','licensed_staffing_partner','prime_contract_future']) THEN RAISE EXCEPTION 'Geçersiz çözüm modeli.' USING ERRCODE='22023'; END IF;
  ELSIF k=ANY(flags) THEN
   IF jsonb_typeof(p_data->k)<>'boolean' OR (v='false' AND ((idx>=5 AND k=flags[1]) OR (idx>=6 AND k=ANY(flags[2:5])) OR (idx>=7 AND k=flags[6]) OR (idx>=9 AND k=flags[7]))) THEN RAISE EXCEPTION 'Geçersiz kontrol.' USING ERRCODE='22023'; END IF;
  ELSE RAISE EXCEPTION 'Desteklenmeyen değişiklik.' USING ERRCODE='22023'; END IF;
  s:=s||p_data;
 ELSE
  IF p_data<>'{}'::jsonb OR idx IS NULL OR idx>=cardinality(phases) THEN RAISE EXCEPTION 'Geçersiz aşama.' USING ERRCODE='22023'; END IF;
  next_idx:=idx+1;
  IF s->>'verification_status'='unverified' OR EXISTS(SELECT 1 FROM jsonb_array_elements(t) x WHERE x->>'phase'=phases[idx] AND x->>'status'<>'done')
  OR (next_idx>=4 AND s->>'bid_decision'<>'pursue')
  OR (next_idx>=5 AND s->(flags[1]) IS DISTINCT FROM 'true'::jsonb)
  OR (next_idx>=6 AND EXISTS(SELECT 1 FROM unnest(flags[2:5]) f WHERE s->f IS DISTINCT FROM 'true'::jsonb))
  OR (next_idx>=7 AND s->(flags[6]) IS DISTINCT FROM 'true'::jsonb)
  OR (next_idx>=9 AND s->(flags[7]) IS DISTINCT FROM 'true'::jsonb)
  THEN RAISE EXCEPTION 'Aşama kontrolleri tamamlanmadı.' USING ERRCODE='55000'; END IF;
  s:=s||jsonb_build_object('process_stage',phases[next_idx]);
 END IF;
 IF s=q.state AND t=q.tasks THEN RETURN jsonb_build_object('ok',true,'id',q.id,'revision',q.revision,'changed',false); END IF;
 UPDATE atlas_app.private_opportunities SET state=s,tasks=t,revision=revision+1 WHERE id=q.id RETURNING * INTO q;
 RETURN jsonb_build_object('ok',true,'id',q.id,'revision',q.revision,'changed',true);
END $function$;
REVOKE ALL ON FUNCTION atlas_app.admin_private_opportunity(text,uuid,uuid,integer,jsonb) FROM PUBLIC,anonymous;
GRANT EXECUTE ON FUNCTION atlas_app.admin_private_opportunity(text,uuid,uuid,integer,jsonb) TO authenticated;
COMMIT;
