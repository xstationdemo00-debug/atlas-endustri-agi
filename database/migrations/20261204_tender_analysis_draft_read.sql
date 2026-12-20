BEGIN;
CREATE OR REPLACE FUNCTION atlas_app.admin_list_my_tender_analysis_drafts(p_limit integer DEFAULT 50)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER
SET search_path TO 'pg_catalog','atlas_app','pg_temp' AS $function$
DECLARE actor text:=nullif(auth.user_id(),''); result jsonb;
BEGIN
 IF actor IS NULL OR NOT EXISTS (
   SELECT 1 FROM neon_auth."user" u WHERE u.id::text=actor
    AND u."emailVerified" IS TRUE AND coalesce(u.banned,false)=false
 ) OR atlas_app.current_member_role()->>'role' IS DISTINCT FROM 'admin'
 THEN RAISE EXCEPTION 'Yönetici yetkisi gerekli.' USING ERRCODE='42501'; END IF;
 IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 50
 THEN RAISE EXCEPTION 'Geçersiz liste sınırı.' USING ERRCODE='22023'; END IF;
 SELECT coalesce(jsonb_agg(jsonb_build_object(
   'id',d.id,'title',d.title,'created_at',d.created_at,'state','draft',
   'item_count',jsonb_array_length(d.items)
 ) ORDER BY d.created_at DESC,d.id DESC),'[]'::jsonb) INTO result
 FROM (SELECT id,title,created_at,items FROM atlas_app.tender_analysis_drafts
       WHERE creator_auth_user_id=actor ORDER BY created_at DESC,id DESC LIMIT p_limit) d;
 RETURN jsonb_build_object('ok',true,'items',result);
END $function$;

CREATE OR REPLACE FUNCTION atlas_app.admin_get_my_tender_analysis_draft(p_id uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER
SET search_path TO 'pg_catalog','atlas_app','pg_temp' AS $function$
DECLARE actor text:=nullif(auth.user_id(),''); draft atlas_app.tender_analysis_drafts%ROWTYPE; projected jsonb;
BEGIN
 IF actor IS NULL OR NOT EXISTS (
   SELECT 1 FROM neon_auth."user" u WHERE u.id::text=actor
    AND u."emailVerified" IS TRUE AND coalesce(u.banned,false)=false
 ) OR atlas_app.current_member_role()->>'role' IS DISTINCT FROM 'admin'
 THEN RAISE EXCEPTION 'Yönetici yetkisi gerekli.' USING ERRCODE='42501'; END IF;
 SELECT * INTO draft FROM atlas_app.tender_analysis_drafts
 WHERE id=p_id AND creator_auth_user_id=actor;
 IF NOT FOUND THEN RAISE EXCEPTION 'Taslak bulunamadı veya erişim yetkiniz yok.' USING ERRCODE='42501'; END IF;
 SELECT jsonb_agg(jsonb_build_object(
   'position_no',ordinal,'code',item->'code','description',item->'description',
   'unit',item->'unit','quantity',item->'quantity','review_status','pending'
 ) ORDER BY ordinal) INTO projected
 FROM jsonb_array_elements(draft.items) WITH ORDINALITY AS x(item,ordinal);
 RETURN jsonb_build_object('ok',true,'id',draft.id,'title',draft.title,'created_at',draft.created_at,
  'state','draft','item_count',jsonb_array_length(draft.items),'items',projected);
END $function$;
REVOKE ALL ON FUNCTION atlas_app.admin_list_my_tender_analysis_drafts(integer),atlas_app.admin_get_my_tender_analysis_draft(uuid) FROM PUBLIC,anonymous;
GRANT EXECUTE ON FUNCTION atlas_app.admin_list_my_tender_analysis_drafts(integer),atlas_app.admin_get_my_tender_analysis_draft(uuid) TO authenticated;
COMMIT;
