BEGIN;
-- Deterministic private draft matching; no source verification or technical approval.
CREATE TABLE IF NOT EXISTS atlas_app.tender_draft_technical_matches (
 draft_id uuid PRIMARY KEY REFERENCES atlas_app.tender_analysis_drafts(id) ON DELETE RESTRICT,
 result jsonb NOT NULL,
 created_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE atlas_app.tender_draft_technical_matches ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON atlas_app.tender_draft_technical_matches FROM PUBLIC,anonymous,authenticated;

CREATE OR REPLACE FUNCTION atlas_app.admin_match_tender_draft_technical(p_draft_id uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'pg_catalog','atlas_app','pg_temp' AS $function$
DECLARE actor text:=nullif(auth.user_id(),''); draft_items jsonb; src text;
 lines text[]; line text; trimmed text; header text[]; code text; active_code text;
 active_line integer; body text:=''; idx integer; count_sections integer:=0;
 sections jsonb:='{}'::jsonb; duplicates jsonb:='[]'::jsonb;
 item_codes jsonb:='{}'::jsonb; item jsonb; section record;
 matches jsonb:='[]'::jsonb; missing jsonb:='[]'::jsonb; unmatched jsonb:='[]'::jsonb;
 result_data jsonb; previous_result jsonb; changed boolean:=false;
BEGIN
 IF actor IS NULL OR NOT EXISTS (
   SELECT 1 FROM neon_auth."user" u WHERE u.id::text=actor
    AND u."emailVerified" IS TRUE AND coalesce(u.banned,false)=false
 ) OR atlas_app.current_member_role()->>'role' IS DISTINCT FROM 'admin'
 THEN RAISE EXCEPTION 'Yönetici yetkisi gerekli.' USING ERRCODE='42501'; END IF;
 SELECT items INTO draft_items FROM atlas_app.tender_analysis_drafts
 WHERE id=p_draft_id AND creator_auth_user_id=actor FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Taslak bulunamadı veya erişim yetkiniz yok.' USING ERRCODE='42501'; END IF;
 SELECT source_text INTO src FROM atlas_app.tender_draft_sources
 WHERE draft_id=p_draft_id AND source_kind='technical_txt';
 IF NOT FOUND THEN RAISE EXCEPTION 'Önce teknik TXT kaynağı gerekli.' USING ERRCODE='55000'; END IF;
 IF octet_length(src)>1000000 OR strpos(src,chr(65533))>0
 THEN RAISE EXCEPTION 'Geçersiz teknik metin.' USING ERRCODE='22023'; END IF;
 IF left(src,1)=chr(65279) THEN src:=substr(src,2); END IF;
 lines:=string_to_array(replace(replace(src,E'\r\n',E'\n'),E'\r',E'\n'),E'\n');
 IF cardinality(lines)>20000 THEN RAISE EXCEPTION 'Teknik satır sınırı.' USING ERRCODE='22023'; END IF;
 FOR item IN SELECT value FROM jsonb_array_elements(draft_items) LOOP
  code:=upper(translate(item->>'code','İı','Ii') COLLATE "C");
  IF code IS NULL OR code COLLATE "C" !~ '^[A-Z0-9][A-Z0-9._/-]{0,59}$' OR item_codes ? code
  THEN RAISE EXCEPTION 'Belirsiz taslak poz kodu.' USING ERRCODE='22023'; END IF;
  item_codes:=item_codes||jsonb_build_object(code,item->>'code');
 END LOOP;
 -- Sentinel flushes the last section. Recognize only explicit POZ or GASKI.BO headers.
 FOR idx IN 1..coalesce(cardinality(lines),0)+1 LOOP
  line:=lines[idx];
  trimmed:=btrim(translate(line,'İı','Ii'),E' \t');
  header:=regexp_match(trimmed COLLATE "C", '^\[POZ:[[:blank:]]*([A-Za-z0-9][A-Za-z0-9._/-]{0,59})[[:blank:]]*\]$','i');
  IF header IS NULL THEN header:=regexp_match(trimmed COLLATE "C",'^(GASKI\.BO\.[0-9]{1,6})$','i'); END IF;
  IF idx<=cardinality(lines) AND header IS NULL AND trimmed COLLATE "C" ~* '^\[POZ[[:blank:]]*:'
  THEN RAISE EXCEPTION 'Geçersiz poz başlığı, satır %',idx USING ERRCODE='22023'; END IF;
  IF header IS NOT NULL OR idx>coalesce(cardinality(lines),0) THEN
   IF active_code IS NOT NULL THEN
    body:=btrim(body,E' \t\n\r');
    IF body='' OR char_length(body)>10000
    THEN RAISE EXCEPTION 'Boş veya uzun teknik tarif.' USING ERRCODE='22023'; END IF;
    IF sections ? active_code THEN
     IF NOT (duplicates ? active_code) THEN duplicates:=duplicates||jsonb_build_array(active_code); END IF;
    ELSE
     sections:=sections||jsonb_build_object(active_code,jsonb_build_object('text',body,'line',active_line));
    END IF;
   END IF;
   active_code:=NULL; body:='';
   IF header IS NOT NULL THEN
    count_sections:=count_sections+1;
    IF count_sections>200 THEN RAISE EXCEPTION 'Teknik tarif sınırı.' USING ERRCODE='22023'; END IF;
    active_code:=upper(header[1] COLLATE "C"); active_line:=idx;
   END IF;
  ELSIF active_code IS NOT NULL THEN
   body:=body||line||E'\n';
   IF char_length(body)>10001 THEN RAISE EXCEPTION 'Teknik tarif sınırı.' USING ERRCODE='22023'; END IF;
  END IF;
 END LOOP;
 IF count_sections=0 THEN RAISE EXCEPTION 'Teknik tarif başlığı bulunamadı.' USING ERRCODE='22023'; END IF;
 FOR section IN SELECT key,value FROM jsonb_each(sections) ORDER BY (value->>'line')::integer LOOP
  IF duplicates ? section.key THEN CONTINUE; END IF;
  IF NOT (item_codes ? section.key) THEN
   unmatched:=unmatched||jsonb_build_array(section.key);
  ELSE
   matches:=matches||jsonb_build_array(jsonb_build_object(
    'code',item_codes->>section.key,'source_section',section.key,'source_text',section.value->>'text',
    'source_line',(section.value->>'line')::integer,'review_status','pending'));
  END IF;
 END LOOP;
 FOR item IN SELECT value FROM jsonb_array_elements(draft_items) LOOP
  code:=upper(translate(item->>'code','İı','Ii') COLLATE "C");
  IF NOT (sections ? code) OR duplicates ? code THEN missing:=missing||jsonb_build_array(item->>'code'); END IF;
 END LOOP;
 result_data:=jsonb_build_object('clauses_found',count_sections,'matches',matches,
  'unmatched_codes',unmatched,'duplicate_source_codes',duplicates,'missing_item_codes',missing);
 SELECT result INTO previous_result FROM atlas_app.tender_draft_technical_matches WHERE draft_id=p_draft_id;
 IF FOUND THEN
  IF previous_result IS DISTINCT FROM result_data
  THEN RAISE EXCEPTION 'Teknik eşleşme sessizce değiştirilemez.' USING ERRCODE='55000'; END IF;
 ELSE
  INSERT INTO atlas_app.tender_draft_technical_matches(draft_id,result) VALUES(p_draft_id,result_data);
  changed:=true;
 END IF;
 RETURN jsonb_build_object('ok',true,'draft_id',p_draft_id,'state','pending_review','changed',changed,
 'clauses_found',count_sections,'matched_to_items',jsonb_array_length(matches),
 'unmatched_count',jsonb_array_length(unmatched),'duplicate_count',jsonb_array_length(duplicates),
 'missing_count',jsonb_array_length(missing));
END $function$;
REVOKE ALL ON FUNCTION atlas_app.admin_match_tender_draft_technical(uuid) FROM PUBLIC,anonymous;
GRANT EXECUTE ON FUNCTION atlas_app.admin_match_tender_draft_technical(uuid) TO authenticated;
COMMIT;
