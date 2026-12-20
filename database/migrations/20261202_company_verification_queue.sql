BEGIN;
CREATE OR REPLACE FUNCTION atlas_app.admin_company_verification_queue(p_limit integer DEFAULT 50)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER
SET search_path TO 'pg_catalog','atlas_app','pg_temp' AS $$
DECLARE
 actor text:=nullif(auth.user_id(),'');
 result jsonb;
BEGIN
 IF actor IS NULL OR NOT EXISTS (
  SELECT 1 FROM neon_auth."user"
  WHERE id::text=actor AND "emailVerified" IS TRUE AND coalesce(banned,false)=false
 ) OR atlas_app.current_member_role()->>'role' IS DISTINCT FROM 'admin' THEN
  RAISE EXCEPTION 'Yönetici yetkisi gerekli.' USING ERRCODE='42501';
 END IF;
 IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 THEN
  RAISE EXCEPTION 'Geçersiz liste sınırı.' USING ERRCODE='22023';
 END IF;
 SELECT coalesce(jsonb_agg(jsonb_build_object(
  'id',q.receipt_id,'company_id',q.company_id,'company_name',q.company_name,
  'city',q.city,'submitted_at',q.submitted_at,'evidence',q.evidence_types
 ) ORDER BY q.submitted_at DESC,q.receipt_id DESC),'[]'::jsonb) INTO result
 FROM (
  SELECT i.id AS receipt_id,i.company_id,left(c.payload->>'name',160) AS company_name,
    left(c.payload->>'city',90) AS city,i.submitted_at,
    (SELECT coalesce(jsonb_agg(jsonb_build_object('type',d.document_type,'state',d.state)
      ORDER BY d.document_type),'[]'::jsonb)
     FROM atlas_app.company_verification_evidence d
     WHERE d.id=ANY(i.evidence_ids) AND d.company_id=i.company_id
       AND d.uploader_auth_user_id=i.requester_auth_user_id) AS evidence_types
  FROM atlas_app.company_verification_intake i
  JOIN atlas_app.entity_records c ON c.id=i.company_id AND c.entity_type='Company'
    AND c.owner_auth_user_id=i.requester_auth_user_id
    AND c.is_demo IS FALSE AND c.legacy_source_id IS NULL
  WHERE i.state='submitted' AND c.status IN ('draft','pending','approved')
  ORDER BY i.submitted_at DESC,i.id DESC LIMIT p_limit
 ) q;
 RETURN jsonb_build_object('ok',true,'items',result);
END $$;
REVOKE ALL ON FUNCTION atlas_app.admin_company_verification_queue(integer) FROM PUBLIC,anonymous;
GRANT EXECUTE ON FUNCTION atlas_app.admin_company_verification_queue(integer) TO authenticated;
COMMIT;
