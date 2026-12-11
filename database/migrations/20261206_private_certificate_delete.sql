BEGIN;
CREATE TABLE IF NOT EXISTS atlas_app.private_certificate_deletions (
 note_id uuid PRIMARY KEY,
 owner_auth_user_id text NOT NULL,
 request_id uuid NOT NULL,
 deleted_at timestamptz NOT NULL DEFAULT now(),
 UNIQUE(owner_auth_user_id,request_id)
);
ALTER TABLE atlas_app.private_certificate_deletions ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON atlas_app.private_certificate_deletions FROM PUBLIC,anonymous,authenticated;
CREATE OR REPLACE FUNCTION atlas_app.delete_private_certificate_note(p_id uuid,p_confirm boolean)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'pg_catalog','atlas_app','pg_temp' AS $function$
DECLARE actor text:=nullif(auth.user_id(),''); req uuid;
BEGIN
 IF actor IS NULL OR NOT EXISTS(SELECT 1 FROM neon_auth."user" u WHERE u.id::text=actor
 AND u."emailVerified" IS TRUE AND coalesce(u.banned,false)=false)
 THEN RAISE EXCEPTION 'Doğrulanmış hesap gerekli.' USING ERRCODE='42501'; END IF;
 IF p_id IS NULL OR p_confirm IS DISTINCT FROM true
 THEN RAISE EXCEPTION 'Açık silme onayı gerekli.' USING ERRCODE='22023'; END IF;
 PERFORM pg_advisory_xact_lock(20261206,613);
 SELECT request_id INTO req FROM atlas_app.private_certificate_notes WHERE id=p_id AND owner_auth_user_id=actor FOR UPDATE;
 IF NOT FOUND THEN
  IF EXISTS(SELECT 1 FROM atlas_app.private_certificate_deletions WHERE note_id=p_id AND owner_auth_user_id=actor)
  THEN RETURN jsonb_build_object('ok',true,'id',p_id,'state','deleted','changed',false); END IF;
  RAISE EXCEPTION 'Not bulunamadı veya erişim yetkiniz yok.' USING ERRCODE='42501';
 END IF;
 INSERT INTO atlas_app.private_certificate_deletions(note_id,owner_auth_user_id,request_id) VALUES(p_id,actor,req);
 DELETE FROM atlas_app.private_certificate_notes WHERE id=p_id AND owner_auth_user_id=actor;
 RETURN jsonb_build_object('ok',true,'id',p_id,'state','deleted','changed',true);
END $function$;
REVOKE ALL ON FUNCTION atlas_app.delete_private_certificate_note(uuid,boolean) FROM PUBLIC,anonymous;
GRANT EXECUTE ON FUNCTION atlas_app.delete_private_certificate_note(uuid,boolean) TO authenticated;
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
 IF EXISTS(SELECT 1 FROM atlas_app.private_certificate_deletions WHERE owner_auth_user_id=actor AND request_id=p_request_id)
 THEN RAISE EXCEPTION 'Silinmiş not isteği yeniden kullanılamaz.' USING ERRCODE='55000'; END IF;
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
