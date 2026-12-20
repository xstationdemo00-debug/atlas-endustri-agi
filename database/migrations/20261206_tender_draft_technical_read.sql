BEGIN;
-- Only the draft owner can read private technical results. No source download or approval.
CREATE OR REPLACE FUNCTION atlas_app.admin_get_tender_draft_technical(p_draft_id uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER
SET search_path TO 'pg_catalog','atlas_app','pg_temp' AS $function$
DECLARE actor text:=nullif(auth.user_id(),''); saved jsonb; source_summary jsonb; projected jsonb;
BEGIN
 IF actor IS NULL OR NOT EXISTS (
   SELECT 1 FROM neon_auth."user" u WHERE u.id::text=actor
    AND u."emailVerified" IS TRUE AND coalesce(u.banned,false)=false
 ) OR atlas_app.current_member_role()->>'role' IS DISTINCT FROM 'admin'
 THEN RAISE EXCEPTION 'Yönetici yetkisi gerekli.' USING ERRCODE='42501'; END IF;
 IF NOT EXISTS(SELECT 1 FROM atlas_app.tender_analysis_drafts
  WHERE id=p_draft_id AND creator_auth_user_id=actor)
 THEN RAISE EXCEPTION 'Taslak bulunamadı veya erişim yetkiniz yok.' USING ERRCODE='42501'; END IF;
 SELECT coalesce(jsonb_agg(jsonb_build_object('kind',source_kind,'byte_count',octet_length(source_text),
  'state','pending_review') ORDER BY source_kind),'[]'::jsonb) INTO source_summary
 FROM atlas_app.tender_draft_sources WHERE draft_id=p_draft_id;
 SELECT result INTO saved FROM atlas_app.tender_draft_technical_matches WHERE draft_id=p_draft_id;
 IF NOT FOUND THEN
  RETURN jsonb_build_object('ok',true,'draft_id',p_draft_id,'state','not_run','sources',source_summary,'result',NULL);
 END IF;
 SELECT coalesce(jsonb_agg(jsonb_build_object('code',item->'code','source_section',item->'source_section',
  'source_text',item->'source_text','source_line',item->'source_line','review_status','pending')
  ORDER BY ordinal),'[]'::jsonb) INTO projected
 FROM jsonb_array_elements(saved->'matches') WITH ORDINALITY AS x(item,ordinal);
 RETURN jsonb_build_object('ok',true,'draft_id',p_draft_id,'state','pending_review','sources',source_summary,
  'result',jsonb_build_object('clauses_found',saved->'clauses_found','matches',projected,
   'unmatched_codes',saved->'unmatched_codes','duplicate_source_codes',saved->'duplicate_source_codes',
   'missing_item_codes',saved->'missing_item_codes'));
END $function$;
REVOKE ALL ON FUNCTION atlas_app.admin_get_tender_draft_technical(uuid) FROM PUBLIC,anonymous;
GRANT EXECUTE ON FUNCTION atlas_app.admin_get_tender_draft_technical(uuid) TO authenticated;
COMMIT;
