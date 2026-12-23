-- Control dispute decision with an optional refund (slot 070): idempotency ledger. One row per (operator, key);
-- a dispute is decided at most once, so dispute_id is unique too. The same key with another payload is a conflict.
CREATE TABLE control_dispute_decision (
    actor_subject   text        NOT NULL CHECK (length(actor_subject) BETWEEN 1 AND 128),
    idempotency_key uuid        NOT NULL,
    dispute_id      uuid        NOT NULL UNIQUE REFERENCES dispute (id),
    request_hash    text        NOT NULL CHECK (length(request_hash) = 64),
    outcome         text        NOT NULL CHECK (outcome IN ('resolved', 'rejected')),
    refunded_tenge  integer     NOT NULL DEFAULT 0 CHECK (refunded_tenge >= 0),
    created_at      timestamptz NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY (actor_subject, idempotency_key)
);
