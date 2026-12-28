-- STEP 3 of the DB order: explicit grants for the runtime role (never default privileges).
-- Run by the migration owner AFTER Flyway succeeded. Replace :runtime_role with flags_app.
GRANT USAGE ON SCHEMA public TO :runtime_role;
GRANT SELECT, INSERT, UPDATE ON feature_flag TO :runtime_role;
GRANT SELECT, INSERT ON feature_flag_audit TO :runtime_role;
REVOKE ALL ON flyway_schema_history FROM :runtime_role;
