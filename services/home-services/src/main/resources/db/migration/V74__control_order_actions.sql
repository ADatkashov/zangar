-- Control order actions (044 communications, 045 reschedule, 046 cancel), ADR-018.
-- Idempotency ledger for operator actions: one row per (operator, key); the same key with another payload is a conflict.
CREATE TABLE control_order_action (
    actor_subject   text        NOT NULL CHECK (length(actor_subject) BETWEEN 1 AND 128),
    idempotency_key text        NOT NULL CHECK (length(idempotency_key) BETWEEN 8 AND 64),
    booking_id      uuid        NOT NULL REFERENCES booking_request (id),
    action          text        NOT NULL CHECK (action IN ('cancel', 'reschedule')),
    request_hash    text        NOT NULL CHECK (length(request_hash) = 64),
    reason          text        NOT NULL CHECK (char_length(btrim(reason)) BETWEEN 5 AND 300),
    created_at      timestamptz NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY (actor_subject, idempotency_key)
);
CREATE INDEX control_order_action_booking ON control_order_action (booking_id, created_at);

-- Internal operator notes: visible to Control only, never sent to the client, business or specialist.
CREATE TABLE booking_control_note (
    id             uuid PRIMARY KEY,
    booking_id     uuid        NOT NULL REFERENCES booking_request (id),
    author_subject text        NOT NULL CHECK (length(author_subject) BETWEEN 1 AND 128),
    body           text        NOT NULL CHECK (char_length(btrim(body)) BETWEEN 1 AND 1000),
    created_at     timestamptz NOT NULL DEFAULT clock_timestamp()
);
CREATE INDEX booking_control_note_booking ON booking_control_note (booking_id, created_at);
