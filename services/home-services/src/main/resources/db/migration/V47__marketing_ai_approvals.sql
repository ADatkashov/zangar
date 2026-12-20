-- Approval Center for AI-proposed changes. Approved parameters are immutable; statuses move only along the allowed graph; nothing is deleted.
CREATE TABLE mkt_ai_approval (
    id                   uuid PRIMARY KEY,
    action_type          text        NOT NULL CHECK (action_type IN ('launch_campaign')),
    kind                 text        NOT NULL CHECK (kind IN ('INTERNAL_CHANGE', 'EXTERNAL_SPEND')),
    status               text        NOT NULL CHECK (status IN ('DRAFT', 'PENDING_APPROVAL', 'APPROVED', 'REJECTED', 'EXECUTING', 'EXECUTED', 'FAILED', 'CANCELLED', 'EXPIRED')),
    params               jsonb       NOT NULL CHECK (jsonb_typeof(params) = 'object' AND pg_column_size(params) <= 4000),
    spend_tenge          bigint      NOT NULL DEFAULT 0 CHECK (spend_tenge >= 0),
    budget_change_percent integer    NOT NULL DEFAULT 0 CHECK (budget_change_percent >= 0),
    rationale            text        CHECK (rationale IS NULL OR length(rationale) <= 1000),
    run_id               uuid        REFERENCES mkt_ai_run (id),
    idempotency_key      text        CHECK (idempotency_key IS NULL OR length(idempotency_key) BETWEEN 8 AND 100),
    requested_by         text        NOT NULL CHECK (length(requested_by) BETWEEN 1 AND 128),
    decided_by           text        CHECK (decided_by IS NULL OR length(decided_by) BETWEEN 1 AND 128),
    decided_at           timestamptz,
    decision_note        text        CHECK (decision_note IS NULL OR length(decision_note) <= 300),
    failure_code         text        CHECK (failure_code IS NULL OR length(failure_code) <= 60),
    expires_at           timestamptz NOT NULL,
    executed_at          timestamptz,
    created_at           timestamptz NOT NULL DEFAULT current_timestamp,
    updated_at           timestamptz NOT NULL DEFAULT current_timestamp
);
CREATE UNIQUE INDEX uq_mkt_ai_approval_idem ON mkt_ai_approval (requested_by, idempotency_key) WHERE idempotency_key IS NOT NULL;
CREATE INDEX idx_mkt_ai_approval_status ON mkt_ai_approval (status, created_at DESC);

CREATE FUNCTION mkt_ai_approval_guard() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION 'mkt_ai_approval rows are never deleted';
    END IF;
    IF NEW.id <> OLD.id OR NEW.action_type <> OLD.action_type OR NEW.kind <> OLD.kind OR NEW.params <> OLD.params
       OR NEW.spend_tenge <> OLD.spend_tenge OR NEW.budget_change_percent <> OLD.budget_change_percent
       OR NEW.requested_by <> OLD.requested_by OR NEW.expires_at <> OLD.expires_at OR NEW.created_at <> OLD.created_at THEN
        RAISE EXCEPTION 'approved parameters are immutable';
    END IF;
    IF NEW.status <> OLD.status AND NOT (
        (OLD.status = 'DRAFT' AND NEW.status IN ('PENDING_APPROVAL', 'CANCELLED')) OR
        (OLD.status = 'PENDING_APPROVAL' AND NEW.status IN ('APPROVED', 'REJECTED', 'CANCELLED', 'EXPIRED')) OR
        (OLD.status = 'APPROVED' AND NEW.status IN ('EXECUTING', 'CANCELLED', 'EXPIRED')) OR
        (OLD.status = 'EXECUTING' AND NEW.status IN ('EXECUTED', 'FAILED'))) THEN
        RAISE EXCEPTION 'invalid approval transition % -> %', OLD.status, NEW.status;
    END IF;
    NEW.updated_at = current_timestamp;
    RETURN NEW;
END;
$$;
CREATE TRIGGER mkt_ai_approval_guard BEFORE UPDATE OR DELETE ON mkt_ai_approval
    FOR EACH ROW EXECUTE FUNCTION mkt_ai_approval_guard();
