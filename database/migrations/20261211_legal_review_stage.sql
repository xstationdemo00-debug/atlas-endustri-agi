BEGIN;
-- Only a private working stage; no legal certification, payment or publication.
CREATE TABLE IF NOT EXISTS atlas_app.legal_review_stage_events (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 task_id uuid NOT NULL,
 actor_auth_user_id text NOT NULL,
 old_stage text NOT NULL CHECK(old_stage IN ('todo','in_review','in_progress')),
 new_stage text NOT NULL CHECK(new_stage IN ('todo','in_review','in_progress')),
 created_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 CHECK(old_stage<>new_stage)
);
ALTER TABLE atlas_app.legal_review_stage_events ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON atlas_app.legal_review_stage_events FROM PUBLIC,anonymous,authenticated;
CREATE OR REPLACE FUNCTION atlas_app.admin_set_legal_review_stage(
 p_id uuid,p_expected_updated_at timestamptz,p_stage text,p_confirm boolean)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'pg_catalog','atlas_app','pg_temp' AS $function$
DECLARE actor text:=nullif(auth.user_id(),''); existing atlas_app.entity_records%ROWTYPE;
 old_stage text; stamp timestamptz;
BEGIN
 IF actor IS NULL OR NOT EXISTS(SELECT 1 FROM neon_auth."user" u WHERE u.id::text=actor
 AND u."emailVerified" IS TRUE AND coalesce(u.banned,false)=false)
 OR atlas_app.current_member_role()->>'role' IS DISTINCT FROM 'admin'
 THEN RAISE EXCEPTION 'Yönetici yetkisi gerekli.' USING ERRCODE='42501'; END IF;
 IF p_id IS NULL OR p_expected_updated_at IS NULL OR NOT isfinite(p_expected_updated_at)
 OR p_stage IS NULL OR p_stage NOT IN ('todo','in_review','in_progress') OR p_confirm IS DISTINCT FROM true
 THEN RAISE EXCEPTION 'Geçersiz veya onaysız inceleme işlemi.' USING ERRCODE='22023'; END IF;
 SELECT * INTO existing FROM atlas_app.entity_records WHERE id=p_id
 AND entity_type='LaunchComplianceTask' AND owner_auth_user_id=actor
 AND is_demo IS FALSE AND legacy_source_id IS NULL FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Kayıt bulunamadı veya erişim reddedildi.' USING ERRCODE='42501'; END IF;
 IF existing.updated_at IS DISTINCT FROM p_expected_updated_at
 THEN RAISE EXCEPTION 'Kayıt değişmiş; yeniden yükleyin.' USING ERRCODE='40001'; END IF;
 old_stage:=existing.payload->>'status';
 IF jsonb_typeof(existing.payload) IS DISTINCT FROM 'object' OR old_stage IS NULL
 OR old_stage NOT IN ('todo','in_review','in_progress')
 THEN RAISE EXCEPTION 'Bu durum güvenli inceleme değişikliğine kapalı.' USING ERRCODE='22023'; END IF;
 IF old_stage=p_stage THEN
  RETURN jsonb_build_object('ok',true,'id',p_id,'stage',old_stage,'updated_at',existing.updated_at,'changed',false);
 END IF;
 stamp:=greatest(clock_timestamp(),existing.updated_at+interval '1 microsecond');
 UPDATE atlas_app.entity_records SET payload=jsonb_set(existing.payload,'{status}',to_jsonb(p_stage)),updated_at=stamp
 WHERE id=p_id RETURNING updated_at INTO stamp;
 INSERT INTO atlas_app.legal_review_stage_events(task_id,actor_auth_user_id,old_stage,new_stage)
 VALUES(p_id,actor,old_stage,p_stage);
 RETURN jsonb_build_object('ok',true,'id',p_id,'stage',p_stage,'updated_at',stamp,'changed',true);
END $function$;
REVOKE ALL ON FUNCTION atlas_app.admin_set_legal_review_stage(uuid,timestamptz,text,boolean) FROM PUBLIC,anonymous;
GRANT EXECUTE ON FUNCTION atlas_app.admin_set_legal_review_stage(uuid,timestamptz,text,boolean) TO authenticated;
COMMIT;
