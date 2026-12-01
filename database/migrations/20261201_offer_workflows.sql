-- Candidate only. Captures the existing Neon offer RPCs in version control.
-- No production execution is implied. Preserve contract/SGK/ISG acceptance gate.
BEGIN;
CREATE TABLE IF NOT EXISTS atlas_app.offer_decision_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  offer_id uuid NOT NULL,
  actor_auth_user_id text NOT NULL,
  decision text NOT NULL CHECK (decision IN ('shortlist','reject')),
  occurred_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE atlas_app.offer_decision_events ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON atlas_app.offer_decision_events FROM PUBLIC, anonymous, authenticated;
CREATE UNIQUE INDEX IF NOT EXISTS atlas_one_offer_per_member_request
  ON atlas_app.entity_records (owner_auth_user_id, ((payload->>'work_request_id')))
  WHERE entity_type='Offer' AND owner_auth_user_id IS NOT NULL
    AND legacy_source_id IS NULL AND is_demo=false;

CREATE OR REPLACE FUNCTION atlas_app.submit_work_request_offer(p_work_request_id uuid, p_amount numeric, p_applicant_name text, p_applicant_type text DEFAULT 'individual'::text, p_duration_days integer DEFAULT 0, p_team_size integer DEFAULT 1, p_notes text DEFAULT ''::text, p_company_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'atlas_app', 'pg_temp'
AS $function$
DECLARE
  v_user text := auth.user_id();
  v_applicant_email text;
  v_owner_email text;
  v_request atlas_app.entity_records%ROWTYPE;
  v_published record;
  v_company atlas_app.entity_records%ROWTYPE;
  v_company_name text := '';
  v_id uuid;
  v_payload jsonb;
BEGIN
  IF v_user IS NULL OR v_user='' THEN
    RAISE EXCEPTION 'Oturum açılması gerekiyor.' USING ERRCODE='42501';
  END IF;
  SELECT lower(email) INTO v_applicant_email
  FROM neon_auth."user"
  WHERE id::text=v_user AND "emailVerified" IS TRUE AND COALESCE(banned,FALSE)=FALSE;
  IF v_applicant_email IS NULL THEN
    RAISE EXCEPTION 'Doğrulanmış e-posta hesabı gerekiyor.' USING ERRCODE='42501';
  END IF;

  IF p_amount IS NULL OR p_amount < 1 OR p_amount > 100000000000
    OR p_amount != round(p_amount,2)
    OR char_length(btrim(COALESCE(p_applicant_name,''))) NOT BETWEEN 2 AND 140
    OR COALESCE(p_applicant_type,'') NOT IN ('company','team','individual')
    OR COALESCE(p_team_size,0) NOT BETWEEN 1 AND 100
    OR COALESCE(p_duration_days,0) NOT BETWEEN 0 AND 3650
    OR char_length(COALESCE(p_notes,'')) > 1500
  THEN
    RAISE EXCEPTION 'Teklif bilgileri geçersiz.' USING ERRCODE='22023';
  END IF;

  SELECT * INTO v_published FROM atlas_app.published_work_requests
   WHERE id=p_work_request_id::text;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'İş talebi doğrulanmış ve yayımlanmış değil.' USING ERRCODE='42501';
  END IF;

  SELECT * INTO v_request FROM atlas_app.entity_records
   WHERE id=p_work_request_id AND entity_type='WorkRequest' AND status='approved'
   AND is_demo=FALSE AND legacy_source_id IS NULL FOR SHARE;
  IF NOT FOUND OR v_request.owner_auth_user_id=v_user THEN
    RAISE EXCEPTION 'Bu iş talebine teklif veremezsiniz.' USING ERRCODE='42501';
  END IF;

  SELECT lower(email) INTO v_owner_email FROM neon_auth."user"
   WHERE id::text=v_request.owner_auth_user_id
     AND "emailVerified" IS TRUE AND COALESCE(banned,FALSE)=FALSE;
  IF v_owner_email IS NULL THEN
    RAISE EXCEPTION 'İşveren kimliği doğrulanmadı.' USING ERRCODE='42501';
  END IF;

  IF p_applicant_type <> 'company' AND p_company_id IS NOT NULL THEN
    RAISE EXCEPTION 'Firma kimliği yalnızca firma teklifinde kullanılabilir.' USING ERRCODE='22023';
  END IF;

  IF p_applicant_type='company' THEN
    IF p_company_id IS NULL THEN
      RAISE EXCEPTION 'Firma teklifi için doğrulanmış firma hesabı gerekir.' USING ERRCODE='42501';
    END IF;
    SELECT * INTO v_company FROM atlas_app.entity_records
     WHERE id=p_company_id AND entity_type='Company'
       AND owner_auth_user_id=v_user AND status='approved'
       AND legacy_source_id IS NULL AND is_demo=FALSE;
    IF NOT FOUND THEN
      RAISE EXCEPTION 'Firma sahipliği ve doğrulaması tamamlanmamış.' USING ERRCODE='42501';
    END IF;
    v_company_name := LEFT(COALESCE(v_company.payload->>'name',''),160);
  ELSE
    v_company_name := LEFT(btrim(p_applicant_name),160);
  END IF;

  v_payload := jsonb_build_object(
    'work_request_id',p_work_request_id::text,
    'project_id',v_published.project_id,
    'project_title',v_published.project_title,
    'company_id',COALESCE(p_company_id::text,''),
    'company_name',v_company_name,
    'owner_email',v_owner_email,
    'request_owner_auth_user_id',v_request.owner_auth_user_id,
    'applicant_name',LEFT(btrim(p_applicant_name),140),
    'applicant_email',v_applicant_email,
    'applicant_type',p_applicant_type,
    'amount',p_amount,
    'currency',v_published.currency,
    'duration_days',p_duration_days,
    'team_size',p_team_size,
    'notes',COALESCE(p_notes,''),
    'status','submitted',
    'is_demo',FALSE
  );
  INSERT INTO atlas_app.entity_records(entity_type,owner_auth_user_id,payload,status,is_demo)
  VALUES('Offer',v_user,v_payload,'pending',FALSE)
  ON CONFLICT DO NOTHING
  RETURNING id INTO v_id;
  IF v_id IS NULL THEN
    RAISE EXCEPTION 'Bu iş talebine zaten teklif verdiniz.' USING ERRCODE='23505';
  END IF;

  INSERT INTO atlas_app.entity_records(entity_type,owner_auth_user_id,payload,status,is_demo)
  VALUES ('Notification',v_request.owner_auth_user_id,jsonb_build_object(
    'user_email',v_owner_email,
    'title','Yeni teklif alındı',
    'body',LEFT(COALESCE(v_published.project_title,'Proje'),90)||' için teklif inceleme bekliyor. Ref:'||v_id::text,
    'type','offer','link','/teklifler','is_read',FALSE
  ),'active',FALSE);

  RETURN jsonb_build_object('ok',TRUE,'id',v_id::text,'status','submitted',
                            'notification_status','created');
END;
$function$;

CREATE OR REPLACE FUNCTION atlas_app.decide_work_request_offer(p_offer_id uuid, p_decision text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'atlas_app', 'pg_temp'
AS $function$
DECLARE
 v_user text := auth.user_id();
 v_offer atlas_app.entity_records%ROWTYPE;
 v_request atlas_app.entity_records%ROWTYPE;
 v_applicant_email text;
 v_state text;
 v_request_id uuid;
BEGIN
 IF v_user IS NULL OR v_user='' THEN
   RAISE EXCEPTION 'Oturum açılması gerekiyor.' USING ERRCODE='42501';
 END IF;
 IF NOT EXISTS (
   SELECT 1 FROM neon_auth."user" WHERE id::text=v_user AND "emailVerified" IS TRUE AND COALESCE(banned,FALSE)=FALSE
 ) THEN
   RAISE EXCEPTION 'E-posta doğrulaması gerekiyor.' USING ERRCODE='42501';
 END IF;
 IF p_decision = 'accept' THEN
   RAISE EXCEPTION 'Kabul için her çalışan adına imzalı sözleşme, ücret, SGK, İSG ve yetkili onayları tamamlanmalıdır. Bu geçiş sürümünde kabul kapalıdır.' USING ERRCODE='23514';
 END IF;
 IF p_decision NOT IN ('shortlist','reject') THEN
   RAISE EXCEPTION 'Geçersiz teklif kararı.' USING ERRCODE='22023';
 END IF;
 SELECT * INTO v_offer FROM atlas_app.entity_records
  WHERE id=p_offer_id AND entity_type='Offer' AND owner_auth_user_id IS NOT NULL
    AND status='pending' AND legacy_source_id IS NULL AND is_demo=FALSE
    AND payload->>'status' IN ('submitted','shortlisted')
  FOR UPDATE;
 IF NOT FOUND OR COALESCE(v_offer.payload->>'work_request_id','') !~
   '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$' THEN
   RAISE EXCEPTION 'Teklif bulunamadı veya sonuçlandırılmış.' USING ERRCODE='42501';
 END IF;
 v_request_id := (v_offer.payload->>'work_request_id')::uuid;
 PERFORM 1 FROM atlas_app.published_work_requests WHERE id=v_request_id::text;
 IF NOT FOUND THEN
   RAISE EXCEPTION 'Proje, firma veya iş talebi doğrulanmadı.' USING ERRCODE='42501';
 END IF;
 SELECT * INTO v_request FROM atlas_app.entity_records
  WHERE id=v_request_id AND entity_type='WorkRequest'
   AND status='approved' AND owner_auth_user_id=v_user AND is_demo=FALSE;
 IF NOT FOUND THEN
   RAISE EXCEPTION 'Teklif kararını yalnızca doğrulanmış işveren sahibi verebilir.' USING ERRCODE='42501';
 END IF;
 SELECT lower(email) INTO v_applicant_email FROM neon_auth."user"
  WHERE id::text=v_offer.owner_auth_user_id AND "emailVerified" IS TRUE AND COALESCE(banned,FALSE)=FALSE;
 IF v_applicant_email IS NULL THEN
   RAISE EXCEPTION 'Teklif sahibinin doğrulanmış hesabı bulunamadı.' USING ERRCODE='42501';
 END IF;
 IF p_decision='shortlist' AND v_offer.payload->>'status'='shortlisted' THEN
   RETURN jsonb_build_object('ok',TRUE,'status','shortlisted');
 END IF;
 v_state := CASE WHEN p_decision='reject' THEN 'rejected' ELSE 'shortlisted' END;
 UPDATE atlas_app.entity_records
 SET payload=jsonb_set(payload,'{status}',to_jsonb(v_state),true),
     status=CASE WHEN v_state='rejected' THEN 'rejected' ELSE 'pending' END,
     updated_at=now()
 WHERE id=p_offer_id;
 INSERT INTO atlas_app.offer_decision_events (offer_id,actor_auth_user_id,decision)
 VALUES(p_offer_id,v_user,p_decision);
 INSERT INTO atlas_app.entity_records (entity_type,owner_auth_user_id,payload,status,is_demo)
 VALUES ('Notification',v_offer.owner_auth_user_id,jsonb_build_object(
  'user_email',v_applicant_email,
  'title',CASE WHEN p_decision='reject' THEN 'Teklifiniz reddedildi' ELSE 'Teklifiniz kısa listede' END,
  'body',LEFT(COALESCE(v_offer.payload->>'project_title','Proje'),90)||' için teklif durumunuz güncellendi.',
  'type','offer','link','/teklifler','is_read',FALSE
 ),'active',FALSE);
 RETURN jsonb_build_object('ok',TRUE,'status',v_state);
END;
$function$;

REVOKE ALL ON FUNCTION atlas_app.submit_work_request_offer(uuid,numeric,text,text,integer,integer,text,uuid) FROM PUBLIC, anonymous;
REVOKE ALL ON FUNCTION atlas_app.decide_work_request_offer(uuid,text) FROM PUBLIC, anonymous;
GRANT EXECUTE ON FUNCTION atlas_app.submit_work_request_offer(uuid,numeric,text,text,integer,integer,text,uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION atlas_app.decide_work_request_offer(uuid,text) TO authenticated;
COMMIT;
