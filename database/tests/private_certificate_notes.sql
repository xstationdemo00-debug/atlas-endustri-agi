\set ON_ERROR_STOP on
\ir ../migrations/20261206_private_certificate_notes.sql
BEGIN;
INSERT INTO neon_auth."user"(id,email,"emailVerified",banned) VALUES
 ('cert-banned','cert-banned@example.invalid',true,true);
DO $test$ BEGIN
 IF has_table_privilege('authenticated','atlas_app.private_certificate_notes','SELECT')
 OR has_table_privilege('authenticated','atlas_app.private_certificate_notes','INSERT')
 OR has_table_privilege('authenticated','atlas_app.private_certificate_notes','UPDATE')
 OR has_table_privilege('authenticated','atlas_app.private_certificate_notes','DELETE')
 OR has_function_privilege('anonymous','atlas_app.my_private_certificate_notes()','EXECUTE')
 OR has_function_privilege('anonymous','atlas_app.create_private_certificate_note(uuid,text,text,text,date)','EXECUTE')
 THEN RAISE EXCEPTION 'Unsafe note privileges'; END IF;
END $test$;
SET LOCAL ROLE authenticated;
DO $test$
DECLARE req uuid:='77200000-0000-4000-8000-000000000001'; id text; r jsonb; a text;
BEGIN
 FOREACH a IN ARRAY ARRAY['unverified','cert-banned',''] LOOP
  PERFORM set_config('atlas_test.user_id',a,true);
  BEGIN PERFORM atlas_app.my_private_certificate_notes(); RAISE EXCEPTION 'Unauthorized list';
  EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  BEGIN PERFORM atlas_app.create_private_certificate_note(req,'isg','Fixture','',NULL); RAISE EXCEPTION 'Unauthorized create';
  EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 END LOOP;
 PERFORM set_config('atlas_test.user_id','owner',true);
 IF atlas_app.my_private_certificate_notes() IS DISTINCT FROM '{"ok":true,"items":[]}'::jsonb THEN RAISE EXCEPTION 'Initial list'; END IF;
 r:=atlas_app.create_private_certificate_note(req,'isg',' Fixture ','Issuer',DATE '2030-01-01');id:=r->>'id';
 IF id IS NULL OR r IS DISTINCT FROM jsonb_build_object('ok',true,'id',id,'status','pending','changed',true)
 THEN RAISE EXCEPTION 'Create receipt'; END IF;
 r:=atlas_app.create_private_certificate_note(req,'isg','Fixture','Issuer',DATE '2030-01-01');
 IF r IS DISTINCT FROM jsonb_build_object('ok',true,'id',id,'status','pending','changed',false)
 THEN RAISE EXCEPTION 'Retry receipt'; END IF;
 BEGIN PERFORM atlas_app.create_private_certificate_note(req,'isg','Different','Issuer',DATE '2030-01-01');RAISE EXCEPTION 'Replay changed';
 EXCEPTION WHEN object_not_in_prerequisite_state THEN NULL; END;
 r:=atlas_app.my_private_certificate_notes();
 IF r IS DISTINCT FROM jsonb_build_object('ok',true,'items',jsonb_build_array(jsonb_build_object('id',id,'type','isg','name','Fixture','issuer','Issuer','valid_until','2030-01-01','status','pending')))
 THEN RAISE EXCEPTION 'Invalid list projection'; END IF;
 PERFORM set_config('atlas_test.user_id','invitee',true);
 IF atlas_app.my_private_certificate_notes() IS DISTINCT FROM '{"ok":true,"items":[]}'::jsonb THEN RAISE EXCEPTION 'Other user saw private notes'; END IF;
 PERFORM set_config('atlas_test.user_id','owner',true);
 FOREACH a IN ARRAY ARRAY['saglik','diger','verified'] LOOP
  BEGIN PERFORM atlas_app.create_private_certificate_note(gen_random_uuid(),a,'Fixture','',NULL);RAISE EXCEPTION 'Unsupported type';
  EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 END LOOP;
 BEGIN PERFORM atlas_app.create_private_certificate_note(gen_random_uuid(),'isg',E'bad\nname','',NULL);RAISE EXCEPTION 'Control character';
 EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 BEGIN PERFORM atlas_app.create_private_certificate_note(gen_random_uuid(),'isg','Fixture','',DATE '2200-01-01');RAISE EXCEPTION 'Date bounds';
 EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
END $test$;
RESET ROLE;
DO $test$ BEGIN
 IF (SELECT count(*) FROM atlas_app.private_certificate_notes)<>1
 OR EXISTS(SELECT 1 FROM atlas_app.entity_records WHERE entity_type='Certificate')
 THEN RAISE EXCEPTION 'Unexpected certificate mutation'; END IF;
END $test$;
ROLLBACK;
