-- Authenticated, read-only manufacturing directory.
BEGIN;

CREATE OR REPLACE FUNCTION atlas_app.verified_partner_directory()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path TO 'pg_catalog', 'atlas_app', 'pg_temp'
AS $function$
DECLARE
  member_id text := nullif(auth.user_id(), '');
  companies jsonb;
BEGIN
  IF member_id IS NULL OR NOT EXISTS (
    SELECT 1 FROM neon_auth."user"
    WHERE id::text = member_id AND "emailVerified" IS TRUE AND coalesce(banned, false) = false
  ) THEN
    RAISE EXCEPTION 'Doğrulanmış hesap gerekli.' USING ERRCODE = '42501';
  END IF;

  SELECT coalesce(jsonb_agg(jsonb_build_object(
    'id', c.id::text,
    'company_name', left(btrim(c.payload->>'name'), 160),
    'city', left(btrim(c.payload->>'city'), 100),
    'manufacturing_family', CASE
      WHEN c.payload->>'manufacturing_family' IN (
        'sheet_metal', 'industrial_fabrication', 'industrial_welding', 'piping_process', 'material_supply'
      ) THEN c.payload->>'manufacturing_family'
    END,
    'capability_tags', ARRAY(
      SELECT tag FROM unnest(ARRAY[
        'laser_cutting', 'bending', 'welding', 'machining', 'assembly', 'structural_steel',
        'pipework', 'fabrication', 'stainless_process', 'coating', 'material_supply'
      ]) AS tags(tag)
      WHERE jsonb_typeof(c.payload->'capability_tags') = 'array' AND (c.payload->'capability_tags') ? tag
    ),
    'material_tags', ARRAY(
      SELECT tag FROM unnest(ARRAY['carbon_steel', 'stainless_steel', 'aluminium', 'generic_metal']) AS tags(tag)
      WHERE jsonb_typeof(c.payload->'material_tags') = 'array' AND (c.payload->'material_tags') ? tag
    )
  ) ORDER BY lower(c.payload->>'name'), c.id), '[]'::jsonb)
  INTO companies
  FROM atlas_app.entity_records c
  WHERE c.entity_type = 'Company'
    AND c.status = 'approved'
    AND c.owner_auth_user_id IS NOT NULL
    AND c.is_demo IS FALSE
    AND c.legacy_source_id IS NULL
    AND c.payload->>'verification_status' = 'verified'
    AND c.payload->'cooperation_opt_in' = 'true'::jsonb
    AND nullif(btrim(c.payload->>'name'), '') IS NOT NULL;

  RETURN jsonb_build_object('ok', true, 'companies', companies);
END
$function$;

REVOKE ALL ON FUNCTION atlas_app.verified_partner_directory() FROM PUBLIC, anonymous;
GRANT EXECUTE ON FUNCTION atlas_app.verified_partner_directory() TO authenticated;
COMMIT;
