BEGIN;
-- Administrator attestation only; never initiates or collects payment.
CREATE OR REPLACE FUNCTION atlas_app.admin_tender_subscriptions(p_company_id uuid DEFAULT NULL,p_invoice_reference text DEFAULT NULL,p_valid_until date DEFAULT NULL,p_payment_verified boolean DEFAULT false)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'pg_catalog','atlas_app','pg_temp' AS $$
DECLARE actor text:=nullif(auth.user_id(),''); firms jsonb; subscriptions jsonb; new_id uuid;
BEGIN
 IF actor IS NULL OR NOT EXISTS(SELECT 1 FROM neon_auth."user" WHERE id::text=actor AND "emailVerified" IS TRUE AND coalesce(banned,false)=false)
 OR atlas_app.current_member_role()->>'role' IS DISTINCT FROM 'admin' THEN
 RAISE EXCEPTION 'Yönetici yetkisi gerekli' USING ERRCODE='42501'; END IF;
 IF p_company_id IS NULL THEN
 IF p_invoice_reference IS NOT NULL OR p_valid_until IS NOT NULL OR p_payment_verified IS TRUE THEN RAISE EXCEPTION 'Firma gerekli' USING ERRCODE='22023'; END IF;
 SELECT coalesce(jsonb_agg(jsonb_build_object('id',c.id,'name',left(c.payload->>'name',160),'verification_status','verified','is_demo',false)),'[]'::jsonb) INTO firms
 FROM (SELECT * FROM atlas_app.entity_records WHERE entity_type='Company' AND status='approved' AND is_demo=false AND legacy_source_id IS NULL AND owner_auth_user_id IS NOT NULL AND payload->>'verification_status'='verified' ORDER BY id LIMIT 250) c;
 SELECT coalesce(jsonb_agg(jsonb_build_object('id',s.id,'company_id',s.payload->>'company_id','status',CASE WHEN s.payload->>'status'='active' AND s.payload->>'valid_until'<to_char(now() AT TIME ZONE 'Europe/Istanbul','YYYY-MM-DD') THEN 'expired' ELSE s.payload->>'status' END,'payment_verified',s.payload->'payment_verified','valid_until',s.payload->>'valid_until')),'[]'::jsonb) INTO subscriptions
 FROM (SELECT * FROM atlas_app.entity_records WHERE entity_type='TenderAlertSubscription' AND is_demo=false AND legacy_source_id IS NULL ORDER BY id LIMIT 250) s;
 RETURN jsonb_build_object('ok',true,'companies',firms,'subscriptions',subscriptions);
 END IF;
 IF p_payment_verified IS DISTINCT FROM true OR nullif(btrim(p_invoice_reference),'') IS NULL OR length(p_invoice_reference)>200 OR p_valid_until IS NULL OR p_valid_until<(now() AT TIME ZONE 'Europe/Istanbul')::date OR NOT isfinite(p_valid_until) THEN
 RAISE EXCEPTION 'Belgeli ödeme ve geçerli tarih gerekli' USING ERRCODE='22023'; END IF;
 -- Lock the company row to serialize activation attempts.
 PERFORM 1 FROM atlas_app.entity_records c JOIN neon_auth."user" u ON u.id::text=c.owner_auth_user_id
 WHERE c.id=p_company_id AND c.entity_type='Company' AND c.status='approved' AND c.is_demo=false AND c.legacy_source_id IS NULL AND c.payload->>'verification_status'='verified' AND u."emailVerified" IS TRUE AND coalesce(u.banned,false)=false FOR UPDATE OF c;
 IF NOT FOUND THEN RAISE EXCEPTION 'Doğrulanmış firma gerekli' USING ERRCODE='42501'; END IF;
 IF EXISTS(SELECT 1 FROM atlas_app.entity_records s WHERE s.entity_type='TenderAlertSubscription' AND s.status='active' AND s.is_demo=false AND s.legacy_source_id IS NULL AND s.payload->>'company_id'=p_company_id::text AND s.payload->>'status'='active' AND s.payload->'payment_verified'='true'::jsonb AND s.payload->>'valid_until'>=to_char(now() AT TIME ZONE 'Europe/Istanbul','YYYY-MM-DD')) THEN
 RAISE EXCEPTION 'Aktif abonelik mevcut' USING ERRCODE='23505'; END IF;
 INSERT INTO atlas_app.entity_records(entity_type,owner_auth_user_id,status,is_demo,payload)
 VALUES('TenderAlertSubscription',actor,'active',false,jsonb_build_object('company_id',p_company_id,'status','active','plan_name','Pilot ihale eşleştirme üyeliği','payment_verified',true,'payment_verified_at',now(),'valid_until',p_valid_until,'invoice_reference',btrim(p_invoice_reference),'is_demo',false)) RETURNING id INTO new_id;
 RETURN jsonb_build_object('ok',true,'id',new_id);
END $$;
REVOKE ALL ON FUNCTION atlas_app.admin_tender_subscriptions(uuid,text,date,boolean) FROM PUBLIC,anonymous;
GRANT EXECUTE ON FUNCTION atlas_app.admin_tender_subscriptions(uuid,text,date,boolean) TO authenticated;
COMMIT;
