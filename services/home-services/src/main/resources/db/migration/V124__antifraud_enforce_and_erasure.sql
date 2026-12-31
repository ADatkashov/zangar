-- Anti-fraud, second slice: one rule can refuse one action (ENFORCE), signals carry the facts they counted, one more
-- monitor-only rule, and signals and cases of an account can be erased with it. No new table.
SET LOCAL lock_timeout = '10s';

-- ENFORCE exists only for the rule whose refusal the server implements: a new order over the booking limit.
ALTER TABLE risk_rule DROP CONSTRAINT risk_rule_mode_check;
ALTER TABLE risk_rule ADD CONSTRAINT risk_rule_mode_check CHECK (mode IN ('DISABLED', 'MONITOR_ONLY', 'MANUAL_REVIEW')
    OR (mode = 'ENFORCE' AND rule_key = 'client_booking_burst'));
ALTER TABLE risk_rule DROP CONSTRAINT risk_rule_rule_key_check;
ALTER TABLE risk_rule ADD CONSTRAINT risk_rule_rule_key_check CHECK (rule_key IN
    ('client_booking_burst', 'client_cancellation_burst', 'repeated_access_denied', 'client_dispute_burst'));
INSERT INTO risk_rule (rule_key, version, mode, threshold, window_minutes, reason, changed_by) VALUES
    ('client_dispute_burst', 1, 'MONITOR_ONLY', 3, 43200, 'Initial monitor-only rule', 'system');

-- Which occurrences were counted: time and an order, dispute or action reference. Signals stored before stay empty.
ALTER TABLE risk_signal ADD COLUMN facts text[] NOT NULL DEFAULT '{}';

-- Signals and case history stay append-only, except that they are removed while the account's deletion is executed.
CREATE FUNCTION risk_signal_guard() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF TG_OP = 'DELETE' AND EXISTS (SELECT 1 FROM account_deletion_request r
                                    WHERE r.subject = OLD.subject_id AND r.status = 'pending') THEN
        RETURN OLD;
    END IF;
    RAISE EXCEPTION '% is append-only', TG_TABLE_NAME USING ERRCODE = '23000';
END $$;
CREATE FUNCTION fraud_case_event_guard() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF TG_OP = 'DELETE' AND EXISTS (SELECT 1 FROM fraud_case c JOIN account_deletion_request r ON r.subject = c.subject_id
                                    WHERE c.id = OLD.case_id AND r.status = 'pending') THEN
        RETURN OLD;
    END IF;
    RAISE EXCEPTION '% is append-only', TG_TABLE_NAME USING ERRCODE = '23000';
END $$;
DROP TRIGGER risk_signal_no_change ON risk_signal;
CREATE TRIGGER risk_signal_no_change BEFORE UPDATE OR DELETE ON risk_signal
    FOR EACH ROW EXECUTE FUNCTION risk_signal_guard();
DROP TRIGGER fraud_case_event_no_change ON fraud_case_event;
CREATE TRIGGER fraud_case_event_no_change BEFORE UPDATE OR DELETE ON fraud_case_event
    FOR EACH ROW EXECUTE FUNCTION fraud_case_event_guard();
