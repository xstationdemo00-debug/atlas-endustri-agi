BEGIN;
-- Lifecycle only: no payments, refunds, or changes to payment evidence.
CREATE OR REPLACE FUNCTION atlas_app.admin_set_tender_subscription_status(
  p_subscription_id uuid, p_status text
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'pg_catalog','atlas_app','pg_temp' AS $$
DECLARE
 actor text := nullif(auth.user_id(),'');
 previous_status text;
BEGIN
 IF actor IS NULL OR NOT EXISTS (
  SELECT 1 FROM neon_auth."user"
  WHERE id::text=actor AND "emailVerified" IS TRUE AND coalesce(banned,false)=false
 ) OR atlas_app.current_member_role()->>'role' IS DISTINCT FROM 'admin' THEN
  RAISE EXCEPTION 'Yönetici yetkisi gerekli' USING ERRCODE='42501';
 END IF;
 IF p_subscription_id IS NULL OR p_status IS NULL OR p_status NOT IN ('suspended','cancelled') THEN
  RAISE EXCEPTION 'Geçersiz abonelik işlemi' USING ERRCODE='22023';
 END IF;

 SELECT s.payload->>'status' INTO previous_status
 FROM atlas_app.entity_records s
 WHERE s.id=p_subscription_id AND s.entity_type='TenderAlertSubscription'
   AND s.is_demo IS FALSE AND s.legacy_source_id IS NULL
   AND s.owner_auth_user_id IS NOT NULL
 FOR UPDATE;
 IF NOT FOUND THEN
  RAISE EXCEPTION 'Abonelik bulunamadı' USING ERRCODE='P0002';
 END IF;
 IF previous_status=p_status THEN
  RETURN jsonb_build_object('ok',true,'id',p_subscription_id,'status',p_status,'changed',false);
 END IF;
 IF previous_status IS DISTINCT FROM 'active'
   AND NOT (previous_status IS NOT DISTINCT FROM 'suspended' AND p_status='cancelled') THEN
  RAISE EXCEPTION 'Bu abonelik durumu değiştirilemez' USING ERRCODE='22023';
 END IF;

 -- Matching requires payload.status=active as well as the record state.
 -- Keep the generic record state intact; it is not the subscription lifecycle.
 UPDATE atlas_app.entity_records
 SET payload=payload || jsonb_build_object(
  'status',p_status,'status_changed_at',now(),'status_changed_by',actor)
 WHERE id=p_subscription_id;

 RETURN jsonb_build_object('ok',true,'id',p_subscription_id,'status',p_status,'changed',true);
END $$;
REVOKE ALL ON FUNCTION atlas_app.admin_set_tender_subscription_status(uuid,text) FROM PUBLIC,anonymous;
GRANT EXECUTE ON FUNCTION atlas_app.admin_set_tender_subscription_status(uuid,text) TO authenticated;
COMMIT;
