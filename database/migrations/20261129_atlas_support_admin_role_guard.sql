-- Fail closed for both support admin RPCs when role lookup returns SQL NULL
-- or omits the role. Apply after 20261115_atlas_support_workflow.sql.
-- CREATE OR REPLACE preserves the existing function owners and execute grants.
BEGIN;

CREATE OR REPLACE FUNCTION atlas_app.admin_list_support_tickets(p_limit integer DEFAULT 200)
 RETURNS SETOF atlas_app.support_tickets
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'atlas_app', 'pg_temp'
AS $function$
BEGIN
 IF nullif(auth.user_id(), '') IS NULL OR
    (atlas_app.current_member_role()->>'role') IS DISTINCT FROM 'admin'
 THEN RAISE EXCEPTION 'Yönetici yetkisi gerekli' USING ERRCODE='42501'; END IF;
 RETURN QUERY SELECT * FROM atlas_app.support_tickets ORDER BY created_at DESC LIMIT least(greatest(COALESCE(p_limit,200),1),200);
END;$function$;

CREATE OR REPLACE FUNCTION atlas_app.admin_update_support_ticket(p_id uuid, p_status text, p_priority text, p_assigned_group text, p_internal_note text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'atlas_app', 'pg_temp'
AS $function$
DECLARE v_old text; v_user text:=auth.user_id();
BEGIN
 IF nullif(v_user, '') IS NULL OR
    (atlas_app.current_member_role()->>'role') IS DISTINCT FROM 'admin'
 THEN RAISE EXCEPTION 'Yönetici yetkisi gerekli' USING ERRCODE='42501'; END IF;
 IF p_status NOT IN ('new','triaging','awaiting_details','referred','resolved','closed') OR
    p_priority NOT IN ('low','normal','high') OR
    p_assigned_group NOT IN ('platform','commercial','technical_partner','legal_partner','finance_partner') OR
    char_length(COALESCE(p_internal_note,''))>2500
 THEN RAISE EXCEPTION 'Destek güncellemesi geçersiz' USING ERRCODE='22023'; END IF;
 SELECT status INTO v_old FROM atlas_app.support_tickets WHERE id=p_id FOR UPDATE;
 IF v_old IS NULL THEN RAISE EXCEPTION 'Destek kaydı bulunamadı' USING ERRCODE='P0002'; END IF;
 UPDATE atlas_app.support_tickets SET status=p_status,priority=p_priority,
    assigned_group=p_assigned_group,internal_note=COALESCE(p_internal_note,''),updated_at=NOW()
 WHERE id=p_id;
 INSERT INTO atlas_app.support_ticket_events(ticket_id,actor_auth_user_id,old_status,new_status)
 VALUES(p_id,v_user,v_old,p_status);
 RETURN jsonb_build_object('ok',TRUE,'id',p_id,'status',p_status);
END;$function$;

COMMIT;
