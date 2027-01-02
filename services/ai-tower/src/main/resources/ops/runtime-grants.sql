-- STEP 3 of the DB order: explicit grants for the runtime role (never default privileges).
-- Run by the migration owner AFTER Flyway succeeded. Replace :runtime_role with ai_tower_app.
GRANT USAGE ON SCHEMA public TO :runtime_role;
GRANT SELECT, INSERT, UPDATE ON agent, principal, task, task_dependency, run, review, approval, control_state,
    message, decision, observation TO :runtime_role;
-- Observations are replaced per source and kind.
GRANT DELETE ON observation TO :runtime_role;
-- The audit log is append-only for the application.
GRANT SELECT, INSERT ON audit_log TO :runtime_role;
