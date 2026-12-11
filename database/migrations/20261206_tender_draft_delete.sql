BEGIN;
CREATE TABLE IF NOT EXISTS atlas_app.tender_draft_deletion_receipts (
 draft_id uuid PRIMARY KEY,
 creator_auth_user_id text NOT NULL,
 request_id uuid NOT NULL,
 deleted_at timestamptz NOT NULL DEFAULT now(),
 removed_sources integer NOT NULL CHECK (removed_sources BETWEEN 0 AND 2),
 removed_technical boolean NOT NULL,
 UNIQUE(creator_auth_user_id,request_id)
);
ALTER TABLE atlas_app.tender_draft_deletion_receipts ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON atlas_app.tender_draft_deletion_receipts FROM PUBLIC,anonymous,authenticated;
CREATE OR REPLACE FUNCTION atlas_app.admin_delete_private_tender_draft(p_draft_id uuid,p_confirm boolean)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'pg_catalog','atlas_app','pg_temp' AS $function$
DECLARE actor text:=nullif(auth.user_id(),''); draft atlas_app.tender_analysis_drafts%ROWTYPE;
 prior atlas_app.tender_draft_deletion_receipts%ROWTYPE; removed_sources integer; removed_matches integer;
BEGIN
 IF actor IS NULL OR NOT EXISTS (
   SELECT 1 FROM neon_auth."user" u WHERE u.id::text=actor
    AND u."emailVerified" IS TRUE AND coalesce(u.banned,false)=false
 ) OR atlas_app.current_member_role()->>'role' IS DISTINCT FROM 'admin'
 THEN RAISE EXCEPTION 'Yönetici yetkisi gerekli.' USING ERRCODE='42501'; END IF;
 IF p_draft_id IS NULL OR p_confirm IS DISTINCT FROM true
 THEN RAISE EXCEPTION 'Açık silme onayı gerekli.' USING ERRCODE='22023'; END IF;
 PERFORM pg_advisory_xact_lock(20261204,912);
 SELECT * INTO draft FROM atlas_app.tender_analysis_drafts
 WHERE id=p_draft_id AND creator_auth_user_id=actor FOR UPDATE;
 IF NOT FOUND THEN
  SELECT * INTO prior FROM atlas_app.tender_draft_deletion_receipts
  WHERE draft_id=p_draft_id AND creator_auth_user_id=actor;
  IF NOT FOUND THEN RAISE EXCEPTION 'Taslak bulunamadı veya erişim yetkiniz yok.' USING ERRCODE='42501'; END IF;
  RETURN jsonb_build_object('ok',true,'draft_id',p_draft_id,'state','deleted',
   'removed_sources',prior.removed_sources,'removed_technical',prior.removed_technical,'changed',false);
 END IF;
 DELETE FROM atlas_app.tender_draft_technical_matches WHERE draft_id=p_draft_id;
 GET DIAGNOSTICS removed_matches = ROW_COUNT;
 DELETE FROM atlas_app.tender_draft_sources WHERE draft_id=p_draft_id;
 GET DIAGNOSTICS removed_sources = ROW_COUNT;
 INSERT INTO atlas_app.tender_draft_deletion_receipts
 (draft_id,creator_auth_user_id,request_id,removed_sources,removed_technical)
 VALUES(p_draft_id,actor,draft.request_id,removed_sources,removed_matches=1);
 DELETE FROM atlas_app.tender_analysis_drafts WHERE id=p_draft_id;
 RETURN jsonb_build_object('ok',true,'draft_id',p_draft_id,'state','deleted',
  'removed_sources',removed_sources,'removed_technical',removed_matches=1,'changed',true);
END $function$;
REVOKE ALL ON FUNCTION atlas_app.admin_delete_private_tender_draft(uuid,boolean) FROM PUBLIC,anonymous;
GRANT EXECUTE ON FUNCTION atlas_app.admin_delete_private_tender_draft(uuid,boolean) TO authenticated;
CREATE OR REPLACE FUNCTION atlas_app.admin_create_tender_analysis_draft(p_request_id uuid,p_title text,p_items jsonb)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'pg_catalog','atlas_app','pg_temp' AS $function$
DECLARE
 actor text:=nullif(auth.user_id(),'');
 title_clean text;
 item jsonb; code text; code_key text; description text; unit text; quantity numeric;
 seen text[]:=ARRAY[]::text[]; normalized jsonb:='[]'::jsonb;
 old_row atlas_app.tender_analysis_drafts%ROWTYPE; new_id uuid;
BEGIN
 IF actor IS NULL OR NOT EXISTS (
   SELECT 1 FROM neon_auth."user" u WHERE u.id::text=actor
    AND u."emailVerified" IS TRUE AND coalesce(u.banned,false)=false
 ) OR atlas_app.current_member_role()->>'role' IS DISTINCT FROM 'admin'
 THEN RAISE EXCEPTION 'Yönetici yetkisi gerekli.' USING ERRCODE='42501'; END IF;
 title_clean:=btrim(p_title);
 IF p_request_id IS NULL OR title_clean IS NULL OR char_length(title_clean) NOT BETWEEN 1 AND 180
 OR title_clean ~ '[[:cntrl:]]'
 THEN RAISE EXCEPTION 'Geçersiz taslak kimliği veya başlığı.' USING ERRCODE='22023'; END IF;
 IF jsonb_typeof(p_items) IS DISTINCT FROM 'array' OR pg_column_size(p_items)>1000000
 THEN RAISE EXCEPTION 'Geçersiz iş kalemi listesi.' USING ERRCODE='22023'; END IF;
 IF jsonb_array_length(p_items) NOT BETWEEN 1 AND 200
 THEN RAISE EXCEPTION 'En fazla 200 iş kalemi.' USING ERRCODE='22023'; END IF;
 FOR item IN SELECT value FROM jsonb_array_elements(p_items) LOOP
  IF jsonb_typeof(item) IS DISTINCT FROM 'object'
  THEN RAISE EXCEPTION 'Geçersiz iş kalemi.' USING ERRCODE='22023'; END IF;
  IF item-ARRAY['code','description','unit','quantity'] <> '{}'::jsonb
    OR jsonb_typeof(item->'code') IS DISTINCT FROM 'string'
    OR jsonb_typeof(item->'description') IS DISTINCT FROM 'string'
    OR jsonb_typeof(item->'unit') IS DISTINCT FROM 'string'
    OR jsonb_typeof(item->'quantity') IS DISTINCT FROM 'number'
  THEN RAISE EXCEPTION 'İş kaleminde yalnız poz, açıklama, birim ve miktar kabul edilir.' USING ERRCODE='22023'; END IF;
  code:=btrim(item->>'code'); description:=btrim(item->>'description'); unit:=btrim(item->>'unit');
  quantity:=(item->>'quantity')::numeric;
  IF code COLLATE "C" !~ '^[A-Za-z0-9][A-Za-z0-9._/-]{0,59}$'
   OR char_length(description) NOT BETWEEN 1 AND 1000
   OR char_length(unit) NOT BETWEEN 1 AND 12 OR unit ~ '[[:cntrl:]]'
   OR replace(replace(description,E'\n',''),E'\t','') ~ '[[:cntrl:]]'
   OR quantity<=0 OR quantity>=1000000000 OR quantity<>trunc(quantity,6)
  THEN RAISE EXCEPTION 'İş kalemi değerleri geçersiz.' USING ERRCODE='22023'; END IF;
  code_key:=upper(code COLLATE "C");
  IF code_key=ANY(seen) THEN RAISE EXCEPTION 'Tekrarlanan poz kodu.' USING ERRCODE='22023'; END IF;
  seen:=array_append(seen,code_key);
  normalized:=normalized||jsonb_build_array(jsonb_build_object(
   'position_no',cardinality(seen),'code',code,'description',description,'unit',unit,
   'quantity',quantity,'review_status','pending'
  ));
 END LOOP;
 PERFORM pg_advisory_xact_lock(20261204,912);
 IF EXISTS(SELECT 1 FROM atlas_app.tender_draft_deletion_receipts
   WHERE creator_auth_user_id=actor AND request_id=p_request_id)
 THEN RAISE EXCEPTION 'Silinmiş taslak isteği yeniden kullanılamaz.' USING ERRCODE='55000'; END IF;
 SELECT * INTO old_row FROM atlas_app.tender_analysis_drafts d
 WHERE d.creator_auth_user_id=actor AND d.request_id=p_request_id;
 IF FOUND THEN
  IF old_row.title IS DISTINCT FROM title_clean OR old_row.items IS DISTINCT FROM normalized
  THEN RAISE EXCEPTION 'İstek kimliği farklı içerikle tekrar kullanılamaz.' USING ERRCODE='55000'; END IF;
  RETURN jsonb_build_object('ok',true,'id',old_row.id,'state','draft','item_count',jsonb_array_length(normalized),'changed',false);
 END IF;
 IF (SELECT count(*) FROM atlas_app.tender_analysis_drafts WHERE creator_auth_user_id=actor)>=50
 OR (SELECT count(*) FROM atlas_app.tender_analysis_drafts)>=500
 THEN RAISE EXCEPTION 'Özel ihale taslak kotası dolu.' USING ERRCODE='54000'; END IF;
 INSERT INTO atlas_app.tender_analysis_drafts(creator_auth_user_id,request_id,title,items)
 VALUES(actor,p_request_id,title_clean,normalized) RETURNING id INTO new_id;
 RETURN jsonb_build_object('ok',true,'id',new_id,'state','draft','item_count',jsonb_array_length(normalized),'changed',true);
END $function$;
REVOKE ALL ON FUNCTION atlas_app.admin_create_tender_analysis_draft(uuid,text,jsonb) FROM PUBLIC,anonymous;
GRANT EXECUTE ON FUNCTION atlas_app.admin_create_tender_analysis_draft(uuid,text,jsonb) TO authenticated;

COMMIT;
