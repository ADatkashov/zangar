-- Security & Trust, first slice: security events, incidents with a timeline, a monitor-only rule engine with fraud cases,
-- and removal of a company member. Subjects are pseudonymous Keycloak ids; no phone, address, IP address or token.

CREATE FUNCTION security_history_immutable() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    RAISE EXCEPTION '% is append-only', TG_TABLE_NAME;
END $$;

CREATE TABLE security_event (
    id             bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    type           text        NOT NULL CHECK (type ~ '^[a-z_]{1,40}$'),
    occurred_at    timestamptz NOT NULL DEFAULT clock_timestamp(),
    actor_subject  text        NOT NULL CHECK (length(actor_subject) BETWEEN 1 AND 128),
    actor_role     text        NOT NULL CHECK (actor_role IN ('consumer', 'business', 'pro', 'control', 'system', 'unknown')),
    action         text        NOT NULL CHECK (length(action) BETWEEN 1 AND 160),
    resource_type  text        CHECK (resource_type ~ '^[a-z_]{1,40}$'),
    resource_id    text        CHECK (length(resource_id) <= 128),
    city_id        uuid,
    correlation_id text        CHECK (length(correlation_id) <= 64),
    result         text        NOT NULL CHECK (result IN ('SUCCESS', 'DENIED')),
    reason_code    text        CHECK (reason_code ~ '^[a-z0-9_]{1,64}$'),
    severity       text        NOT NULL CHECK (severity IN ('INFO', 'LOW', 'MEDIUM', 'HIGH')),
    -- Set only for events a caller can trigger at will: at most one row per actor, type and minute.
    dedupe_key     text        UNIQUE
);
CREATE INDEX security_event_time ON security_event (occurred_at DESC, id DESC);
CREATE INDEX security_event_type ON security_event (type, occurred_at DESC);
CREATE INDEX security_event_actor ON security_event (actor_subject, occurred_at DESC);
CREATE TRIGGER security_event_no_change BEFORE UPDATE OR DELETE ON security_event
    FOR EACH ROW EXECUTE FUNCTION security_history_immutable();
CREATE TRIGGER security_event_no_truncate BEFORE TRUNCATE ON security_event
    FOR EACH STATEMENT EXECUTE FUNCTION security_history_immutable();

CREATE TABLE security_incident (
    id               uuid PRIMARY KEY,
    title            text        NOT NULL CHECK (length(btrim(title)) BETWEEN 1 AND 200),
    category         text        NOT NULL CHECK (category IN ('ACCESS', 'ACCOUNT', 'FRAUD', 'DATA', 'AVAILABILITY', 'OTHER')),
    severity         text        NOT NULL CHECK (severity IN ('P0', 'P1', 'P2', 'P3')),
    status           text        NOT NULL CHECK (status IN ('OPEN', 'TRIAGED', 'CONTAINED', 'RESOLVED', 'CLOSED')),
    assignee_subject text        CHECK (length(assignee_subject) BETWEEN 1 AND 128),
    city_id          uuid,
    version          integer     NOT NULL DEFAULT 1,
    created_by       text        NOT NULL,
    created_at       timestamptz NOT NULL DEFAULT clock_timestamp(),
    updated_at       timestamptz NOT NULL DEFAULT clock_timestamp()
);
CREATE INDEX security_incident_list ON security_incident (status, severity, created_at DESC);

CREATE TABLE security_incident_event (
    id            bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    incident_id   uuid        NOT NULL REFERENCES security_incident (id),
    kind          text        NOT NULL CHECK (kind IN ('CREATED', 'ASSIGNED', 'SEVERITY_CHANGED', 'STATUS_CHANGED')),
    from_value    text,
    to_value      text,
    reason        text        NOT NULL CHECK (length(btrim(reason)) BETWEEN 1 AND 500),
    actor_subject text        NOT NULL,
    created_at    timestamptz NOT NULL DEFAULT clock_timestamp()
);
CREATE INDEX security_incident_event_incident ON security_incident_event (incident_id, id);
CREATE TRIGGER security_incident_event_no_change BEFORE UPDATE OR DELETE ON security_incident_event
    FOR EACH ROW EXECUTE FUNCTION security_history_immutable();
CREATE TRIGGER security_incident_event_no_truncate BEFORE TRUNCATE ON security_incident_event
    FOR EACH STATEMENT EXECUTE FUNCTION security_history_immutable();

-- Every change of a rule is a new version; the highest version is in force. There is deliberately no ENFORCE mode.
CREATE TABLE risk_rule (
    rule_key       text        NOT NULL CHECK (rule_key IN ('client_booking_burst', 'client_cancellation_burst', 'repeated_access_denied')),
    version        integer     NOT NULL CHECK (version >= 1),
    mode           text        NOT NULL CHECK (mode IN ('DISABLED', 'MONITOR_ONLY', 'MANUAL_REVIEW')),
    threshold      integer     NOT NULL CHECK (threshold BETWEEN 2 AND 10000),
    window_minutes integer     NOT NULL CHECK (window_minutes BETWEEN 5 AND 43200),
    reason         text        NOT NULL CHECK (length(btrim(reason)) BETWEEN 1 AND 500),
    changed_by     text        NOT NULL,
    created_at     timestamptz NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY (rule_key, version)
);
CREATE TRIGGER risk_rule_no_change BEFORE UPDATE OR DELETE ON risk_rule
    FOR EACH ROW EXECUTE FUNCTION security_history_immutable();
CREATE TRIGGER risk_rule_no_truncate BEFORE TRUNCATE ON risk_rule
    FOR EACH STATEMENT EXECUTE FUNCTION security_history_immutable();
INSERT INTO risk_rule (rule_key, version, mode, threshold, window_minutes, reason, changed_by) VALUES
    ('client_booking_burst', 1, 'MONITOR_ONLY', 8, 60, 'Initial monitor-only rule', 'system'),
    ('client_cancellation_burst', 1, 'MONITOR_ONLY', 5, 1440, 'Initial monitor-only rule', 'system'),
    ('repeated_access_denied', 1, 'MONITOR_ONLY', 5, 60, 'Initial monitor-only rule', 'system');

CREATE TABLE risk_signal (
    id             bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    rule_key       text        NOT NULL,
    rule_version   integer     NOT NULL,
    subject_id     text        NOT NULL CHECK (length(subject_id) BETWEEN 1 AND 128),
    observed       integer     NOT NULL,
    threshold      integer     NOT NULL,
    window_minutes integer     NOT NULL,
    explanation    text        NOT NULL,
    created_at     timestamptz NOT NULL,
    FOREIGN KEY (rule_key, rule_version) REFERENCES risk_rule (rule_key, version)
);
CREATE INDEX risk_signal_subject ON risk_signal (rule_key, subject_id, created_at DESC);
CREATE TRIGGER risk_signal_no_change BEFORE UPDATE OR DELETE ON risk_signal
    FOR EACH ROW EXECUTE FUNCTION security_history_immutable();
CREATE TRIGGER risk_signal_no_truncate BEFORE TRUNCATE ON risk_signal
    FOR EACH STATEMENT EXECUTE FUNCTION security_history_immutable();

CREATE TABLE fraud_case (
    id         uuid PRIMARY KEY,
    rule_key   text        NOT NULL,
    subject_id text        NOT NULL,
    signal_id  bigint      NOT NULL REFERENCES risk_signal (id),
    status     text        NOT NULL CHECK (status IN ('OPEN', 'CONFIRMED', 'FALSE_POSITIVE')),
    created_at timestamptz NOT NULL,
    updated_at timestamptz NOT NULL
);
CREATE UNIQUE INDEX fraud_case_one_open ON fraud_case (rule_key, subject_id) WHERE status = 'OPEN';
CREATE INDEX fraud_case_list ON fraud_case (status, created_at DESC);

CREATE TABLE fraud_case_event (
    id            bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    case_id       uuid        NOT NULL REFERENCES fraud_case (id),
    status        text        NOT NULL CHECK (status IN ('OPEN', 'CONFIRMED', 'FALSE_POSITIVE')),
    reason        text        NOT NULL CHECK (length(btrim(reason)) BETWEEN 1 AND 500),
    actor_subject text        NOT NULL,
    created_at    timestamptz NOT NULL DEFAULT clock_timestamp()
);
CREATE INDEX fraud_case_event_case ON fraud_case_event (case_id, id);
CREATE TRIGGER fraud_case_event_no_change BEFORE UPDATE OR DELETE ON fraud_case_event
    FOR EACH ROW EXECUTE FUNCTION security_history_immutable();
CREATE TRIGGER fraud_case_event_no_truncate BEFORE TRUNCATE ON fraud_case_event
    FOR EACH STATEMENT EXECUTE FUNCTION security_history_immutable();

-- Security operations are part of the Control audit.
ALTER TABLE control_audit_log DROP CONSTRAINT control_audit_log_target_type_check;
ALTER TABLE control_audit_log ADD CONSTRAINT control_audit_log_target_type_check
    CHECK (target_type IN ('operator', 'client', 'order', 'incident', 'fraud_case', 'risk_rule'));

ALTER TABLE partner_member_audit DROP CONSTRAINT partner_member_audit_action_check;
ALTER TABLE partner_member_audit ADD CONSTRAINT partner_member_audit_action_check
    CHECK (action IN ('ROLE_CHANGED', 'INVITE_CREATED', 'INVITE_REVOKED', 'INVITE_ACCEPTED', 'SPECIALIST_LINKED',
                      'SPECIALIST_UNLINKED', 'MEMBER_REMOVED'));

-- A business never loses its last OWNER, by role change or removal. The advisory lock serialises the owners of one
-- business, so two owners demoting or removing each other at the same time cannot both succeed.
CREATE OR REPLACE FUNCTION partner_member_keep_owner() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF OLD.role = 'OWNER' AND (TG_OP = 'DELETE' OR NEW.role <> 'OWNER') THEN
        PERFORM pg_advisory_xact_lock(hashtextextended('partner_owner:' || OLD.partner_id::text, 0));
        IF NOT EXISTS (SELECT 1 FROM partner_member
                       WHERE partner_id = OLD.partner_id AND role = 'OWNER' AND subject <> OLD.subject) THEN
            RAISE EXCEPTION 'last_owner' USING ERRCODE = '23514';
        END IF;
    END IF;
    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;
    RETURN NEW;
END $$;
CREATE TRIGGER partner_member_keep_owner_delete BEFORE DELETE ON partner_member
    FOR EACH ROW EXECUTE FUNCTION partner_member_keep_owner();
