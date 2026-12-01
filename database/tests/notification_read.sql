\set ON_ERROR_STOP on
-- Uses the disposable auth and entity fixtures loaded by the preceding tests.
\ir ../migrations/20261115_notification_read.sql

INSERT INTO atlas_app.entity_records (id,entity_type,owner_auth_user_id,status,legacy_source_id,is_demo,payload)
SELECT ('20000000-0000-4000-8000-' || lpad(n::text,12,'0'))::uuid,
       entity_type,owner_id,status,legacy_source_id,is_demo,'{"subject":"Test notification","is_read":false}'::jsonb
FROM (VALUES
  (1,'Notification','owner','active',NULL,false),
  (2,'Notification','owner','active',NULL,false),
  (3,'Notification','outsider','active',NULL,false),
  (4,'Notification','owner','active','legacy-id',false),
  (5,'Notification','owner','active',NULL,true),
  (6,'Notification','owner','draft',NULL,false),
  (7,'Project','owner','active',NULL,false)
) AS fixture(n,entity_type,owner_id,status,legacy_source_id,is_demo);

DO $$
BEGIN
  IF has_function_privilege('anonymous','atlas_app.mark_my_notifications(uuid)','EXECUTE')
  THEN RAISE EXCEPTION 'Anonymous role has notification update access'; END IF;
END $$;

SET ROLE authenticated;
DO $$
DECLARE
  owned uuid := '20000000-0000-4000-8000-000000000001';
  unrelated uuid := '20000000-0000-4000-8000-000000000003';
BEGIN
  PERFORM set_config('atlas_test.user_id','unverified',false);
  BEGIN
    PERFORM atlas_app.mark_my_notifications();
    RAISE EXCEPTION 'Unverified notification update unexpectedly succeeded';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;

  PERFORM set_config('atlas_test.user_id','owner',false);
  IF atlas_app.mark_my_notifications(unrelated)->>'updated' IS DISTINCT FROM '0'
    OR atlas_app.mark_my_notifications(owned)->>'updated' IS DISTINCT FROM '1'
  THEN RAISE EXCEPTION 'Single-notification ownership check failed'; END IF;
  IF atlas_app.mark_my_notifications(owned)->>'updated' IS DISTINCT FROM '0'
  THEN RAISE EXCEPTION 'Replaying a read updated the record twice'; END IF;
  IF atlas_app.mark_my_notifications()->>'updated' IS DISTINCT FROM '1'
  THEN RAISE EXCEPTION 'Bulk notification update escaped its eligible set'; END IF;
END $$;
RESET ROLE;

DO $$
BEGIN
  IF (SELECT count(*) FROM atlas_app.entity_records WHERE payload->>'is_read'='true') <> 2
    OR EXISTS (
      SELECT 1 FROM atlas_app.entity_records
      WHERE payload->>'is_read'='true' AND (owner_auth_user_id <> 'owner' OR is_demo OR legacy_source_id IS NOT NULL)
    )
  THEN RAISE EXCEPTION 'Unexpected records changed during notification update'; END IF;
END $$;
