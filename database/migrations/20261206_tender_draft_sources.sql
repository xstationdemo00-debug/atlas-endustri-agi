BEGIN;
-- Restricted staging of UTF-8 source text. Not source verification or technical approval.
CREATE TABLE IF NOT EXISTS atlas_app.tender_draft_sources (
 draft_id uuid NOT NULL REFERENCES atlas_app.tender_analysis_drafts(id) ON DELETE RESTRICT,
 source_kind text NOT NULL CHECK (source_kind IN ('quantity_csv','technical_txt')),
 source_text text NOT NULL CHECK (octet_length(source_text) BETWEEN 1 AND 1000000),
 created_at timestamptz NOT NULL DEFAULT now(),
 PRIMARY KEY(draft_id,source_kind)
);
ALTER TABLE atlas_app.tender_draft_sources ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON atlas_app.tender_draft_sources FROM PUBLIC,anonymous,authenticated;

CREATE OR REPLACE FUNCTION atlas_app.admin_stage_tender_draft_source(p_draft_id uuid,p_kind text,p_text text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'pg_catalog','atlas_app','pg_temp' AS $function$
DECLARE actor text:=nullif(auth.user_id(),''); old_text text; changed boolean:=false;
BEGIN
 IF actor IS NULL OR NOT EXISTS (
   SELECT 1 FROM neon_auth."user" u WHERE u.id::text=actor
    AND u."emailVerified" IS TRUE AND coalesce(u.banned,false)=false
 ) OR atlas_app.current_member_role()->>'role' IS DISTINCT FROM 'admin'
 THEN RAISE EXCEPTION 'Yönetici yetkisi gerekli.' USING ERRCODE='42501'; END IF;
 -- Lock parent before reading/inserting sources; future mutation paths must use the same lock.
 PERFORM 1 FROM atlas_app.tender_analysis_drafts
 WHERE id=p_draft_id AND creator_auth_user_id=actor FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Taslak bulunamadı veya erişim yetkiniz yok.' USING ERRCODE='42501'; END IF;
 IF p_kind IS NULL OR p_kind NOT IN ('quantity_csv','technical_txt') OR p_text IS NULL
 OR octet_length(p_text) NOT BETWEEN 1 AND 1000000
 OR btrim(p_text,E' \t\n\r')=''
 OR replace(replace(replace(p_text,E'\n',''),E'\r',''),E'\t','') ~ '[[:cntrl:]]'
 THEN RAISE EXCEPTION 'Geçersiz kaynak metni.' USING ERRCODE='22023'; END IF;
 SELECT source_text INTO old_text FROM atlas_app.tender_draft_sources
 WHERE draft_id=p_draft_id AND source_kind=p_kind;
 IF FOUND THEN
  IF convert_to(old_text,'UTF8') IS DISTINCT FROM convert_to(p_text,'UTF8')
  THEN RAISE EXCEPTION 'Kaynak metni sessizce değiştirilemez.' USING ERRCODE='55000'; END IF;
 ELSE
  INSERT INTO atlas_app.tender_draft_sources(draft_id,source_kind,source_text)
  VALUES(p_draft_id,p_kind,p_text);
  changed:=true;
 END IF;
 RETURN jsonb_build_object('ok',true,'draft_id',p_draft_id,'source_kind',p_kind,
  'byte_count',octet_length(p_text),'state','pending_review','changed',changed);
END $function$;
REVOKE ALL ON FUNCTION atlas_app.admin_stage_tender_draft_source(uuid,text,text) FROM PUBLIC,anonymous;
GRANT EXECUTE ON FUNCTION atlas_app.admin_stage_tender_draft_source(uuid,text,text) TO authenticated;
COMMIT;
