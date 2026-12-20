BEGIN;
-- Independent bounded CSV parser. Not a public RPC; called only by the owner-checked comparison.
CREATE OR REPLACE FUNCTION atlas_app.parse_private_tender_csv(p_source text)
RETURNS jsonb LANGUAGE plpgsql IMMUTABLE
SET search_path TO 'pg_catalog','pg_temp' AS $function$
DECLARE src text; delim text; c text; chars text[]; idx integer:=1; total integer;
 field text:=''; cells text[]:=ARRAY[]::text[]; quoted boolean:=false; closed boolean:=false;
 row_count integer:=0; normalized jsonb:='[]'::jsonb; seen text[]:=ARRAY[]::text[];
 code text; description text; unit text; raw text; qty numeric;
 trim_chars text:=E' \t\n\r'; nonempty boolean;
BEGIN
 IF p_source IS NULL OR octet_length(p_source) NOT BETWEEN 1 AND 1000000
 OR strpos(p_source,chr(65533))>0
 OR replace(replace(replace(p_source,E'\n',''),E'\r',''),E'\t','') ~ '[[:cntrl:]]'
 THEN RAISE EXCEPTION 'Geçersiz CSV metni.' USING ERRCODE='22023'; END IF;
 src:=p_source;
 IF left(src,1)=chr(65279) THEN src:=substr(src,2); END IF;
 src:=replace(replace(src,E'\r\n',E'\n'),E'\r',E'\n');
 delim:=CASE WHEN strpos(split_part(src,E'\n',1),';')>0 THEN ';' ELSE ',' END;
 total:=char_length(src);
 -- Appended newline flushes a final row; an unterminated quoted field fails closed.
 chars:=string_to_array(src||E'\n',NULL);
 WHILE idx<=total+1 LOOP
  c:=chars[idx];
  IF quoted THEN
   IF c='"' THEN
    IF idx<=total AND chars[idx+1]='"' THEN field:=field||'"'; idx:=idx+1;
    ELSE quoted:=false;closed:=true; END IF;
   ELSE field:=field||c; END IF;
  ELSIF c=delim OR c=E'\n' THEN
   cells:=array_append(cells,btrim(field,trim_chars)); field:='';closed:=false;
   IF cardinality(cells)>4 THEN RAISE EXCEPTION 'CSV sütun sınırı.' USING ERRCODE='22023'; END IF;
   IF c=E'\n' THEN
    SELECT EXISTS(SELECT 1 FROM unnest(cells) x WHERE x<>'') INTO nonempty;
    IF nonempty THEN
     row_count:=row_count+1;
     IF row_count>201 OR cardinality(cells)<>4 THEN RAISE EXCEPTION 'CSV satır veya sütun sınırı.' USING ERRCODE='22023'; END IF;
     IF row_count=1 THEN
      IF lower(cells[1] COLLATE "C")<>'poz_kodu' OR lower(cells[2] COLLATE "C")<>'aciklama'
      OR lower(cells[3] COLLATE "C")<>'birim' OR lower(cells[4] COLLATE "C")<>'miktar'
      THEN RAISE EXCEPTION 'Geçersiz CSV başlığı.' USING ERRCODE='22023'; END IF;
     ELSE
      code:=cells[1];description:=cells[2];unit:=cells[3];raw:=cells[4];
      IF delim=';' THEN raw:=replace(raw,',','.'); END IF;
      IF code COLLATE "C" !~ '^[A-Za-z0-9][A-Za-z0-9._/-]{0,59}$'
      OR char_length(description) NOT BETWEEN 1 AND 1000 OR char_length(unit) NOT BETWEEN 1 AND 12
      OR unit ~ '[[:cntrl:]]' OR raw COLLATE "C" !~ '^[0-9]{1,9}(\.[0-9]{1,6})?$'
      THEN RAISE EXCEPTION 'Geçersiz CSV kalemi.' USING ERRCODE='22023'; END IF;
      qty:=raw::numeric;
      IF qty<=0 OR qty>=1000000000 OR upper(code COLLATE "C")=ANY(seen)
      THEN RAISE EXCEPTION 'Geçersiz miktar veya tekrarlanan poz.' USING ERRCODE='22023'; END IF;
      seen:=array_append(seen,upper(code COLLATE "C"));
      normalized:=normalized||jsonb_build_array(jsonb_build_object('position_no',row_count-1,
       'code',code,'description',description,'unit',unit,'quantity',qty,'review_status','pending'));
     END IF;
    END IF;
    cells:=ARRAY[]::text[];
   END IF;
  ELSIF c='"' AND NOT closed AND field='' THEN quoted:=true;
  ELSIF c='"' OR closed THEN RAISE EXCEPTION 'Geçersiz CSV tırnağı.' USING ERRCODE='22023';
  ELSE field:=field||c;
  END IF;
  IF char_length(field)>2000 THEN RAISE EXCEPTION 'CSV alan sınırı.' USING ERRCODE='22023'; END IF;
  idx:=idx+1;
 END LOOP;
 IF quoted OR row_count<2 THEN RAISE EXCEPTION 'Eksik veya kapanmamış CSV.' USING ERRCODE='22023'; END IF;
 RETURN normalized;
END $function$;
REVOKE ALL ON FUNCTION atlas_app.parse_private_tender_csv(text) FROM PUBLIC,anonymous,authenticated;

CREATE OR REPLACE FUNCTION atlas_app.admin_compare_tender_draft_csv(p_draft_id uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'pg_catalog','atlas_app','pg_temp' AS $function$
DECLARE actor text:=nullif(auth.user_id(),''); draft_items jsonb; src text; parsed jsonb; projected jsonb;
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
 WHERE draft_id=p_draft_id AND source_kind='quantity_csv';
 IF NOT FOUND THEN
  RETURN jsonb_build_object('ok',true,'draft_id',p_draft_id,'state','no_source','source_count',NULL,'draft_count',jsonb_array_length(draft_items));
 END IF;
 parsed:=atlas_app.parse_private_tender_csv(src);
 SELECT jsonb_agg(jsonb_build_object('position_no',ordinal,'code',item->'code',
 'description',item->'description','unit',item->'unit','quantity',item->'quantity','review_status','pending') ORDER BY ordinal)
 INTO projected FROM jsonb_array_elements(draft_items) WITH ORDINALITY AS x(item,ordinal);
 RETURN jsonb_build_object('ok',true,'draft_id',p_draft_id,
 'state',CASE WHEN parsed=projected THEN 'consistent' ELSE 'different' END,
 'source_count',jsonb_array_length(parsed),'draft_count',jsonb_array_length(draft_items));
END $function$;
REVOKE ALL ON FUNCTION atlas_app.admin_compare_tender_draft_csv(uuid) FROM PUBLIC,anonymous;
GRANT EXECUTE ON FUNCTION atlas_app.admin_compare_tender_draft_csv(uuid) TO authenticated;
COMMIT;
