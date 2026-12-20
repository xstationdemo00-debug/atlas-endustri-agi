ALTER TABLE atlas_app.support_ticket_events ENABLE ROW LEVEL SECURITY;
REVOKE EXECUTE ON ALL FUNCTIONS IN SCHEMA atlas_app FROM PUBLIC,anonymous;
NOTIFY pgrst, 'reload schema';
