-- Owner-scoped tender preferences. Never changes verification, payment or ownership.
BEGIN;
CREATE OR REPLACE FUNCTION atlas_app.my_tender_preferences(
  p_company_id uuid DEFAULT NULL,
  p_opt_in boolean DEFAULT NULL,
  p_sectors jsonb DEFAULT NULL
)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'pg_catalog','atlas_app','pg_temp'
AS $function$
DECLARE
  actor text:=nullif(auth.user_id(),'');
  companies jsonb;
  sectors jsonb;
  current_company atlas_app.entity_records%ROWTYPE;
BEGIN
  IF actor IS NULL OR NOT EXISTS(
    SELECT 1 FROM neon_auth."user" WHERE id::text=actor
      AND "emailVerified" IS TRUE AND coalesce(banned,false)=false
  ) THEN RAISE EXCEPTION 'Doğrulanmış hesap gerekli.' USING ERRCODE='42501'; END IF;

  IF p_company_id IS NULL THEN
    IF p_opt_in IS NOT NULL OR p_sectors IS NOT NULL THEN
      RAISE EXCEPTION 'Firma seçimi gerekli.' USING ERRCODE='22023';
    END IF;
    SELECT coalesce(jsonb_agg(jsonb_build_object(
      'id',c.id,'name',left(c.payload->>'name',160),
      'opt_in',coalesce(c.payload->'tender_alert_opt_in'='true'::jsonb,false),
      'sectors',to_jsonb(atlas_app._tender_text_tags(c.payload->'tender_alert_interest_sectors')),
      'verification_status',c.payload->>'verification_status'
    ) ORDER BY c.id),'[]'::jsonb) INTO companies
    FROM atlas_app.entity_records c
    WHERE c.entity_type='Company' AND c.owner_auth_user_id=actor
      AND c.is_demo IS FALSE AND c.legacy_source_id IS NULL
      AND c.status IN ('draft','pending','approved');
    RETURN jsonb_build_object('ok',true,'companies',companies);
  END IF;

  IF p_opt_in IS NULL OR jsonb_typeof(p_sectors) IS DISTINCT FROM 'array' THEN
    RAISE EXCEPTION 'Geçerli bildirim tercihi gerekli.' USING ERRCODE='22023';
  END IF;
  IF jsonb_array_length(p_sectors)>30 OR EXISTS(
    SELECT 1 FROM jsonb_array_elements(p_sectors) AS item(value)
    WHERE jsonb_typeof(value)<>'string' OR (value #>> '{}') !~ '^[a-z0-9_]{1,64}$'
  ) THEN RAISE EXCEPTION 'Geçersiz sektör tercihleri.' USING ERRCODE='22023'; END IF;

  SELECT * INTO current_company FROM atlas_app.entity_records
    WHERE id=p_company_id AND entity_type='Company' AND owner_auth_user_id=actor
      AND is_demo IS FALSE AND legacy_source_id IS NULL
      AND status IN ('draft','pending','approved')
    FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Firma bulunamadı veya erişim yetkiniz yok.' USING ERRCODE='42501'; END IF;

  sectors:=to_jsonb(atlas_app._tender_text_tags(p_sectors));
  UPDATE atlas_app.entity_records SET payload=payload||jsonb_build_object(
    'tender_alert_opt_in',p_opt_in,'tender_alert_interest_sectors',sectors
  ),updated_at=now()
  WHERE id=current_company.id;
  RETURN jsonb_build_object('ok',true,'id',current_company.id,'opt_in',p_opt_in,'sectors',sectors);
END
$function$;
REVOKE ALL ON FUNCTION atlas_app.my_tender_preferences(uuid,boolean,jsonb) FROM PUBLIC,anonymous;
GRANT EXECUTE ON FUNCTION atlas_app.my_tender_preferences(uuid,boolean,jsonb) TO authenticated;
COMMIT;
