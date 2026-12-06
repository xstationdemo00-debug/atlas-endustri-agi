\set ON_ERROR_STOP on
\ir ../migrations/20261206_private_certificate_delete.sql
BEGIN;
DO $$ BEGIN
 IF has_table_privilege('authenticated','atlas_app.private_certificate_deletions','SELECT')
 OR has_function_privilege('anonymous','atlas_app.delete_private_certificate_note(uuid,boolean)','EXECUTE')
 THEN RAISE EXCEPTION 'Unsafe deletion grants'; END IF;
END $$;
SET LOCAL ROLE authenticated;
DO $$
DECLARE req uuid:='77300000-0000-4000-8000-000000000001'; id uuid; r jsonb;
BEGIN
 PERFORM set_config('atlas_test.user_id','owner',true);
 r:=atlas_app.create_private_certificate_note(req,'isg','Fixture','',NULL);id:=(r->>'id')::uuid;
 PERFORM set_config('atlas_test.user_id','invitee',true);
 BEGIN PERFORM atlas_app.delete_private_certificate_note(id,true); RAISE EXCEPTION 'Cross-account deletion';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 PERFORM set_config('atlas_test.user_id','owner',true);
 BEGIN PERFORM atlas_app.delete_private_certificate_note(id,false); RAISE EXCEPTION 'Unconfirmed deletion';
 EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 r:=atlas_app.delete_private_certificate_note(id,true);
 IF r IS DISTINCT FROM jsonb_build_object('ok',true,'id',id,'state','deleted','changed',true) THEN RAISE EXCEPTION 'Invalid receipt'; END IF;
 r:=atlas_app.delete_private_certificate_note(id,true);
 IF r IS DISTINCT FROM jsonb_build_object('ok',true,'id',id,'state','deleted','changed',false) THEN RAISE EXCEPTION 'Invalid retry'; END IF;
 IF atlas_app.my_private_certificate_notes() IS DISTINCT FROM '{"ok":true,"items":[]}'::jsonb THEN RAISE EXCEPTION 'Deleted note visible'; END IF;
 BEGIN PERFORM atlas_app.create_private_certificate_note(req,'isg','Fixture','',NULL); RAISE EXCEPTION 'Deleted request resurrected';
 EXCEPTION WHEN object_not_in_prerequisite_state THEN NULL; END;
 PERFORM set_config('atlas_test.user_id','invitee',true);
 BEGIN PERFORM atlas_app.delete_private_certificate_note(id,true); RAISE EXCEPTION 'Cross-account receipt';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
END $$;
RESET ROLE;
DO $$ BEGIN
 IF (SELECT count(*) FROM atlas_app.private_certificate_notes)<>0 OR (SELECT count(*) FROM atlas_app.private_certificate_deletions)<>1
 OR EXISTS(SELECT 1 FROM atlas_app.private_certificate_deletions x WHERE to_jsonb(x)::text LIKE '%Fixture%')
 THEN RAISE EXCEPTION 'Private note content retained'; END IF;
END $$;
ROLLBACK;
