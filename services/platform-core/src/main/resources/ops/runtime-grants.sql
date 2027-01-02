-- STEP 3 of the DB order: explicit grants for the runtime role (never default privileges), only on the core schema.
-- Run by the migration owner AFTER Flyway succeeded. Replace :runtime_role with platform_core_app.
GRANT USAGE ON SCHEMA core TO :runtime_role;
GRANT SELECT, INSERT, UPDATE ON ALL TABLES IN SCHEMA core TO :runtime_role;
-- No DELETE: a module that needs it grants it here, table by table, and lists it in check-runtime-grants.sql.
-- trust: retention of the central audit; a trigger keeps everything younger than 30 days.
GRANT DELETE ON core.trust_audit_event TO :runtime_role;
REVOKE ALL ON core.flyway_schema_history, core.flyway_history_global FROM :runtime_role;
-- identity: rows leave on erasure and retention; the staging copy is reachable only through two delete functions.
GRANT DELETE ON core.identity_record, core.identity_choice, core.identity_consent_evidence,
    core.identity_erasure_request TO :runtime_role;
GRANT EXECUTE ON FUNCTION core.identity_copy_erase(), core.identity_copy_expire(interval) TO :runtime_role;
