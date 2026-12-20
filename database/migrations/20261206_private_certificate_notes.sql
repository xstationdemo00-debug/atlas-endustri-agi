BEGIN;
CREATE TABLE IF NOT EXISTS atlas_app.private_certificate_notes (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 owner_auth_user_id text NOT NULL,
 request_id uuid NOT NULL,
 certificate_type text NOT NULL CHECK(certificate_type IN ('mesleki','isg')),
 name text NOT NULL CHECK(char_length(name) BETWEEN 1 AND 120),
 issuer text NOT NULL CHECK(char_length(issuer) <= 120),
 valid_until date CHECK(valid_until BETWEEN DATE '1900-01-01' AND DATE '2100-12-31'),
 created_at timestamptz NOT NULL DEFAULT now(),
 UNIQUE(owner_auth_user_id,request_id)
);
ALTER TABLE atlas_app.private_certificate_notes ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON atlas_app.private_certificate_notes FROM PUBLIC,anonymous,authenticated;
CREATE OR REPLACE FUNCTION atlas_app.my_private_certificate_notes()
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER
SET search_path TO 'pg_catalog','atlas_app','pg_temp' AS $function$
DECLARE actor text:=nullif(auth.user_id(),''); rows jsonb;
BEGIN
 IF actor IS NULL OR NOT EXISTS(SELECT 1 FROM neon_auth."user" u WHERE u.id::text=actor
 AND u."emailVerified" IS TRUE AND coalesce(u.banned,false)=false)
 THEN RAISE EXCEPTION 'Doğrulanmış hesap gerekli.' USING ERRCODE='42501'; END IF;
 SELECT coalesce(jsonb_agg(jsonb_build_object('id',id,'type',certificate_type,'name',name,
 'issuer',issuer,'valid_until',valid_until,'status','pending') ORDER BY created_at DESC,id),'[]'::jsonb)
 INTO rows FROM atlas_app.private_certificate_notes WHERE owner_auth_user_id=actor;
 RETURN jsonb_build_object('ok',true,'items',rows);
END $function$;
CREATE OR REPLACE FUNCTION atlas_app.create_private_certificate_note(
 p_request_id uuid,p_type text,p_name text,p_issuer text,p_valid_until date)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'pg_catalog','atlas_app','pg_temp' AS $function$
DECLARE actor text:=nullif(auth.user_id(),''); title text:=btrim(p_name); issuer_clean text:=btrim(p_issuer);
 existing atlas_app.private_certificate_notes%ROWTYPE; new_id uuid;
BEGIN
 IF actor IS NULL OR NOT EXISTS(SELECT 1 FROM neon_auth."user" u WHERE u.id::text=actor
 AND u."emailVerified" IS TRUE AND coalesce(u.banned,false)=false)
 THEN RAISE EXCEPTION 'Doğrulanmış hesap gerekli.' USING ERRCODE='42501'; END IF;
 IF p_request_id IS NULL OR p_type IS NULL OR p_type NOT IN ('mesleki','isg')
 OR title IS NULL OR char_length(title) NOT BETWEEN 1 AND 120 OR title ~ '[[:cntrl:]]'
 OR issuer_clean IS NULL OR char_length(issuer_clean)>120 OR issuer_clean ~ '[[:cntrl:]]'
 OR (p_valid_until IS NOT NULL AND p_valid_until NOT BETWEEN DATE '1900-01-01' AND DATE '2100-12-31')
 THEN RAISE EXCEPTION 'Geçersiz belge notu.' USING ERRCODE='22023'; END IF;
 PERFORM pg_advisory_xact_lock(20261206,613);
 SELECT * INTO existing FROM atlas_app.private_certificate_notes
 WHERE owner_auth_user_id=actor AND request_id=p_request_id;
 IF FOUND THEN
  IF existing.certificate_type IS DISTINCT FROM p_type OR existing.name IS DISTINCT FROM title
  OR existing.issuer IS DISTINCT FROM issuer_clean OR existing.valid_until IS DISTINCT FROM p_valid_until
  THEN RAISE EXCEPTION 'İstek kimliği farklı içerikle tekrar kullanılamaz.' USING ERRCODE='55000'; END IF;
  RETURN jsonb_build_object('ok',true,'id',existing.id,'status','pending','changed',false);
 END IF;
 IF (SELECT count(*) FROM atlas_app.private_certificate_notes WHERE owner_auth_user_id=actor)>=50
 OR (SELECT count(*) FROM atlas_app.private_certificate_notes)>=5000
 THEN RAISE EXCEPTION 'Belge notu kotası dolu.' USING ERRCODE='54000'; END IF;
 INSERT INTO atlas_app.private_certificate_notes(owner_auth_user_id,request_id,certificate_type,name,issuer,valid_until)
 VALUES(actor,p_request_id,p_type,title,issuer_clean,p_valid_until) RETURNING id INTO new_id;
 RETURN jsonb_build_object('ok',true,'id',new_id,'status','pending','changed',true);
END $function$;
REVOKE ALL ON FUNCTION atlas_app.my_private_certificate_notes() FROM PUBLIC,anonymous;
REVOKE ALL ON FUNCTION atlas_app.create_private_certificate_note(uuid,text,text,text,date) FROM PUBLIC,anonymous;
GRANT EXECUTE ON FUNCTION atlas_app.my_private_certificate_notes() TO authenticated;
GRANT EXECUTE ON FUNCTION atlas_app.create_private_certificate_note(uuid,text,text,text,date) TO authenticated;
COMMIT;
