-- Versioned security policies. A version is written by one operator and takes effect only when another one approves
-- it; both tables are append-only. These are records: no server behaviour reads their text.
SET LOCAL lock_timeout = '10s';

CREATE TABLE security_policy_version (
    policy_key    text        NOT NULL CHECK (policy_key IN ('access', 'account_recovery', 'acceptable_content', 'verification', 'data_retention',
        'incident_response', 'operator_conduct', 'vendor_review', 'backup')),
    version       integer     NOT NULL CHECK (version > 0),
    title         text        NOT NULL CHECK (length(btrim(title)) BETWEEN 1 AND 200),
    body          text        NOT NULL CHECK (length(btrim(body)) BETWEEN 1 AND 20000),
    reason        text        NOT NULL CHECK (length(btrim(reason)) BETWEEN 1 AND 500),
    restored_from integer     CHECK (restored_from > 0 AND restored_from < version),
    authored_by   text        NOT NULL,
    created_at    timestamptz NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY (policy_key, version)
);

CREATE TABLE security_policy_decision (
    policy_key text        NOT NULL,
    version    integer     NOT NULL,
    decision   text        NOT NULL CHECK (decision IN ('APPROVED', 'REJECTED')),
    reason     text        NOT NULL CHECK (length(btrim(reason)) BETWEEN 1 AND 500),
    decided_by text        NOT NULL,
    decided_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY (policy_key, version),
    FOREIGN KEY (policy_key, version) REFERENCES security_policy_version (policy_key, version)
);

-- The second operator is required here too, not only in the service.
CREATE FUNCTION security_policy_second_operator() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF NEW.decision = 'APPROVED' AND EXISTS (SELECT 1 FROM security_policy_version v
            WHERE v.policy_key = NEW.policy_key AND v.version = NEW.version AND v.authored_by = NEW.decided_by) THEN
        RAISE EXCEPTION 'a policy version is approved by another operator than its author' USING ERRCODE = '23000';
    END IF;
    RETURN NEW;
END $$;
CREATE TRIGGER security_policy_decision_second_operator BEFORE INSERT ON security_policy_decision
    FOR EACH ROW EXECUTE FUNCTION security_policy_second_operator();

CREATE TRIGGER security_policy_version_no_change BEFORE UPDATE OR DELETE ON security_policy_version
    FOR EACH ROW EXECUTE FUNCTION security_history_immutable();
CREATE TRIGGER security_policy_version_no_truncate BEFORE TRUNCATE ON security_policy_version
    FOR EACH STATEMENT EXECUTE FUNCTION security_history_immutable();
CREATE TRIGGER security_policy_decision_no_change BEFORE UPDATE OR DELETE ON security_policy_decision
    FOR EACH ROW EXECUTE FUNCTION security_history_immutable();
CREATE TRIGGER security_policy_decision_no_truncate BEFORE TRUNCATE ON security_policy_decision
    FOR EACH STATEMENT EXECUTE FUNCTION security_history_immutable();

ALTER TABLE control_audit_log DROP CONSTRAINT control_audit_log_target_type_check;
ALTER TABLE control_audit_log ADD CONSTRAINT control_audit_log_target_type_check
    CHECK (target_type IN ('operator', 'client', 'order', 'incident', 'fraud_case', 'risk_rule', 'security_policy'));

-- Platform records, not city data: the city-move catalog is extended so that entries of other migrations stay.
ALTER FUNCTION city_move_catalog() RENAME TO city_move_catalog_before_v131;
CREATE FUNCTION city_move_catalog()
RETURNS TABLE (table_name text, placement text, via_column text, via_table text, key_columns text)
LANGUAGE sql IMMUTABLE AS $$
    SELECT * FROM city_move_catalog_before_v131()
    UNION ALL
    VALUES ('security_policy_version', 'global', NULL::text, NULL::text, NULL::text),
           ('security_policy_decision', 'global', NULL, NULL, NULL)
$$;
