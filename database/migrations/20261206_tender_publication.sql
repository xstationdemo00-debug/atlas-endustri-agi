BEGIN;
CREATE OR REPLACE FUNCTION atlas_app.admin_tender_publication_list()
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER
SET search_path TO 'pg_catalog','atlas_app','pg_temp' AS $function$
DECLARE actor text:=nullif(auth.user_id(),''); items jsonb;
BEGIN
 IF actor IS NULL OR NOT EXISTS(SELECT 1 FROM neon_auth."user" u WHERE u.id::text=actor
 AND u."emailVerified" IS TRUE AND coalesce(u.banned,false)=false)
 OR atlas_app.current_member_role()->>'role' IS DISTINCT FROM 'admin'
 THEN RAISE EXCEPTION 'Yönetici yetkisi gerekli.' USING ERRCODE='42501'; END IF;
 SELECT coalesce(jsonb_agg(jsonb_build_object('id',id,'updated_at',updated_at,
 'title',left(coalesce(payload->>'title',''),230),'public_summary',left(coalesce(payload->>'public_summary',''),600),
 'official_source_url',left(coalesce(payload->>'official_source_url',payload->>'source_url',''),2000),
 'deadline',left(coalesce(payload->>'deadline',''),10),'deadline_time',left(coalesce(payload->>'deadline_time',''),5),
 'city',left(coalesce(payload->>'city',''),80),'industry',left(coalesce(payload->>'industry',''),130),
 'notice_reference',left(coalesce(payload->>'notice_reference',''),55),'source_platform',left(coalesce(payload->>'source_platform',''),90),
 'public_visible',coalesce(payload->'public_visible'='true'::jsonb,false),'is_demo',false)
 ORDER BY updated_at DESC,id),'[]'::jsonb) INTO items
 FROM (SELECT id,updated_at,payload FROM atlas_app.entity_records
 WHERE entity_type='ProjectOpportunity' AND owner_auth_user_id IS NULL AND legacy_source_id IS NOT NULL AND is_demo IS FALSE
 ORDER BY updated_at DESC,id LIMIT 300) q;
 RETURN jsonb_build_object('ok',true,'items',items);
END $function$;
CREATE OR REPLACE FUNCTION atlas_app.admin_set_tender_publication(
 p_id uuid,p_expected_updated_at timestamptz,p_action text,p_patch jsonb,p_confirm boolean)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'pg_catalog','atlas_app','pg_temp' AS $function$
DECLARE actor text:=nullif(auth.user_id(),''); existing atlas_app.entity_records%ROWTYPE;
 k text; v text; clean jsonb:='{}'; new_payload jsonb; stamp timestamptz;
BEGIN
 IF actor IS NULL OR NOT EXISTS(SELECT 1 FROM neon_auth."user" u WHERE u.id::text=actor
 AND u."emailVerified" IS TRUE AND coalesce(u.banned,false)=false)
 OR atlas_app.current_member_role()->>'role' IS DISTINCT FROM 'admin'
 THEN RAISE EXCEPTION 'Yönetici yetkisi gerekli.' USING ERRCODE='42501'; END IF;
 IF p_id IS NULL OR p_expected_updated_at IS NULL OR NOT isfinite(p_expected_updated_at)
 OR p_action IS NULL OR p_action NOT IN ('draft','publish','withdraw') OR p_confirm IS DISTINCT FROM true
 THEN RAISE EXCEPTION 'Geçersiz veya onaysız yayın işlemi.' USING ERRCODE='22023'; END IF;
 SELECT * INTO existing FROM atlas_app.entity_records WHERE id=p_id AND entity_type='ProjectOpportunity'
 AND owner_auth_user_id IS NULL AND legacy_source_id IS NOT NULL AND is_demo IS FALSE FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'İlan bulunamadı veya erişim reddedildi.' USING ERRCODE='42501'; END IF;
 IF existing.updated_at IS DISTINCT FROM p_expected_updated_at THEN
 RAISE EXCEPTION 'Kayıt değişmiş; yeniden yükleyin.' USING ERRCODE='40001'; END IF;
 IF p_action='withdraw' THEN
  IF p_patch IS DISTINCT FROM '{}'::jsonb THEN RAISE EXCEPTION 'Geçersiz geri çekme alanı.' USING ERRCODE='22023'; END IF;
 ELSE
  IF p_patch IS NULL OR jsonb_typeof(p_patch)<>'object'
  OR NOT (p_patch ?& ARRAY['title','public_summary','official_source_url','deadline','deadline_time','city','industry'])
  OR p_patch-ARRAY['title','public_summary','official_source_url','deadline','deadline_time','city','industry']<>'{}'::jsonb
  THEN RAISE EXCEPTION 'Geçersiz ilan alanı.' USING ERRCODE='22023'; END IF;
  FOREACH k IN ARRAY ARRAY['title','public_summary','official_source_url','deadline','deadline_time','city','industry'] LOOP
   IF jsonb_typeof(p_patch->k)<>'string' THEN RAISE EXCEPTION 'Geçersiz alan türü.' USING ERRCODE='22023'; END IF;
   v:=btrim(p_patch->>k);
   IF char_length(v)>(CASE k WHEN 'title' THEN 230 WHEN 'public_summary' THEN 600 WHEN 'official_source_url' THEN 2000 WHEN 'deadline' THEN 10 WHEN 'deadline_time' THEN 5 WHEN 'city' THEN 80 ELSE 130 END)
   OR v ~ '[[:cntrl:]]' THEN RAISE EXCEPTION 'Geçersiz alan uzunluğu veya karakteri.' USING ERRCODE='22023'; END IF;
   clean:=clean||jsonb_build_object(k,v);
  END LOOP;
  IF clean->>'title'='' THEN RAISE EXCEPTION 'Başlık gerekli.' USING ERRCODE='22023'; END IF;
  IF clean->>'deadline'<>'' AND (clean->>'deadline' !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' OR NOT pg_input_is_valid(clean->>'deadline','date'))
  THEN RAISE EXCEPTION 'Geçersiz tarih.' USING ERRCODE='22023'; END IF;
  IF clean->>'deadline_time'<>'' AND clean->>'deadline_time' !~ '^([01][0-9]|2[0-3]):[0-5][0-9]$'
  THEN RAISE EXCEPTION 'Geçersiz saat.' USING ERRCODE='22023'; END IF;
  IF clean->>'official_source_url'<>'' AND (clean->>'official_source_url' !~ '^https://(ekap[.]kik[.]gov[.]tr|gaski[.]gov[.]tr|www[.]gaski[.]gov[.]tr|ted[.]europa[.]eu|www[.]ungm[.]org|ungm[.]org|ecepp[.]ebrd[.]com|projects[.]worldbank[.]org)/[^[:space:]\\]*$')
  THEN RAISE EXCEPTION 'Resmî HTTPS kaynağı gerekli.' USING ERRCODE='22023'; END IF;
  IF p_action='publish' AND (coalesce(existing.payload->>'notice_reference','') !~ '^[0-9]{4}/[0-9]{3,8}$'
  OR char_length(clean->>'public_summary')<30 OR clean->>'official_source_url'='' OR clean->>'deadline'='' OR clean->>'deadline_time'='')
  THEN RAISE EXCEPTION 'Yayın için kaynak, İKN, tarih, saat ve özet gerekli.' USING ERRCODE='22023'; END IF;
  IF p_action='publish' AND
    (((clean->>'deadline')::date + (clean->>'deadline_time')::time)
       AT TIME ZONE 'Europe/Istanbul') <= clock_timestamp()
  THEN RAISE EXCEPTION 'Son teklif süresi dolmuş ilan yayımlanamaz.' USING ERRCODE='22023'; END IF;
 END IF;
 stamp:=greatest(clock_timestamp(),existing.updated_at+interval '1 microsecond');
 new_payload:=existing.payload||clean||jsonb_build_object('public_visible',p_action='publish',
 'verification_status',CASE WHEN p_action='publish' THEN 'source_checked' ELSE 'unverified' END,
 'publication_checked_at',CASE WHEN p_action='publish' THEN to_char(stamp AT TIME ZONE 'UTC','YYYY-MM-DD"T"HH24:MI:SS"Z"') ELSE NULL END);
 UPDATE atlas_app.entity_records SET payload=new_payload,updated_at=stamp WHERE id=p_id;
 RETURN jsonb_build_object('ok',true,'id',p_id,'state',CASE p_action WHEN 'publish' THEN 'published' WHEN 'draft' THEN 'draft' ELSE 'withdrawn' END,
 'updated_at',stamp,'public_visible',p_action='publish');
END $function$;
REVOKE ALL ON FUNCTION atlas_app.admin_tender_publication_list(),atlas_app.admin_set_tender_publication(uuid,timestamptz,text,jsonb,boolean) FROM PUBLIC,anonymous;
GRANT EXECUTE ON FUNCTION atlas_app.admin_tender_publication_list(),atlas_app.admin_set_tender_publication(uuid,timestamptz,text,jsonb,boolean) TO authenticated;
COMMIT;
