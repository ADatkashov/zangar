-- DEV only: grant or revoke the super_admin operator row (ADR-016) of the synthetic Control test account.
-- psql variables: subject, mode (grant|revoke), run. One audit row per actual change; repeating a mode is a no-op.
\set ON_ERROR_STOP on
BEGIN;
-- Read the previous state in its own statement: inside the writing statement the changed row is no longer visible.
CREATE TEMP TABLE before ON COMMIT DROP AS
    SELECT role, active FROM control_operator WHERE subject = :'subject' FOR UPDATE;
WITH granted AS (
    INSERT INTO control_operator AS o (subject, display_name, role, invited_by)
    SELECT :'subject', 'DEV test operator', 'super_admin', 'github-actions:dev-operator-grant'
    WHERE :'mode' = 'grant'
    ON CONFLICT (subject) DO UPDATE
        SET role = 'super_admin', active = true, deactivated_at = NULL, updated_at = clock_timestamp()
        WHERE o.role <> 'super_admin' OR NOT o.active
    RETURNING subject, role, active
), revoked AS (
    UPDATE control_operator SET active = false, deactivated_at = clock_timestamp(), updated_at = clock_timestamp()
    WHERE subject = :'subject' AND active AND :'mode' = 'revoke'
    RETURNING subject, role, active
)
INSERT INTO control_audit_log (actor_subject, actor_role, action, target_type, target_id, before_state, after_state, reason)
SELECT 'github-actions:dev-operator-grant', 'system',
       CASE WHEN :'mode' = 'revoke' THEN 'operator.deactivated'
            WHEN NOT EXISTS (SELECT 1 FROM before) THEN 'operator.invited'
            WHEN (SELECT active FROM before) THEN 'operator.role_changed'
            ELSE 'operator.activated' END,
       'operator', c.subject,
       (SELECT jsonb_build_object('role', role, 'active', active) FROM before),
       jsonb_build_object('role', c.role, 'active', c.active),
       'owner-approved DEV test account, run ' || :'run'
FROM (SELECT * FROM granted UNION ALL SELECT * FROM revoked) c;
SELECT coalesce((SELECT role || ' active=' || active FROM control_operator WHERE subject = :'subject'), 'no operator row') AS state;
COMMIT;
