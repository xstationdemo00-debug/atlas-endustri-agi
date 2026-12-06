\set ON_ERROR_STOP on
DO $$ BEGIN
 IF (SELECT count(*) FROM atlas_app.private_pilot_drafts)<>2
 OR NOT EXISTS(SELECT 1 FROM atlas_app.private_pilot_drafts WHERE owner_auth_user_id='fixture-admin' AND kind='EfficiencyPilot' AND revision=2 AND payload->>'title'='CI efficiency updated' AND payload->>'status'='draft')
 OR NOT EXISTS(SELECT 1 FROM atlas_app.private_pilot_drafts WHERE owner_auth_user_id='fixture-admin' AND kind='FlexibleWorkPilot' AND revision=1 AND payload->>'title'='CI flexible draft' AND payload->'public_visible'='false'::jsonb)
 OR EXISTS(SELECT 1 FROM atlas_app.private_certificate_notes)
 OR (SELECT count(*) FROM atlas_app.private_certificate_deletions WHERE owner_auth_user_id='fixture-member')<>1
 THEN RAISE EXCEPTION 'Browser mutation evidence incorrect'; END IF;
END $$;
