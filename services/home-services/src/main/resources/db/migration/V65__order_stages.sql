-- Order execution report (Business refs 24/25): work stages, master comment, estimate revisions.
-- Expand-only: two new tables and two nullable/defaulted columns; nothing existing changes meaning.

-- Work stages of an order (ref 24 «Этапы работ»). Authored during execution by the assigned specialist or the company.
CREATE TABLE order_stage (
    id               uuid PRIMARY KEY,
    booking_id       uuid        NOT NULL REFERENCES booking_request (id),
    position         integer     NOT NULL CHECK (position BETWEEN 1 AND 12),
    title            text        NOT NULL CHECK (length(title) BETWEEN 1 AND 80),
    status           text        NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','in_progress','done')),
    idempotency_key  text        CHECK (length(idempotency_key) BETWEEN 1 AND 64),
    created_by_role  text        NOT NULL CHECK (created_by_role IN ('pro','business')),
    created_at       timestamptz NOT NULL DEFAULT current_timestamp,
    started_at       timestamptz,
    done_at          timestamptz,
    UNIQUE (booking_id, position)
);
CREATE UNIQUE INDEX uq_order_stage_idem ON order_stage (booking_id, idempotency_key) WHERE idempotency_key IS NOT NULL;

-- One current master comment per order (ref 24 «Комментарий мастера»); every change is also a booking_event.
CREATE TABLE order_work_note (
    booking_id    uuid PRIMARY KEY REFERENCES booking_request (id),
    comment       text        NOT NULL CHECK (length(comment) BETWEEN 1 AND 500),
    updated_role  text        NOT NULL CHECK (updated_role IN ('pro','business')),
    updated_at    timestamptz NOT NULL DEFAULT current_timestamp
);

-- Estimate revision (ref 25 «Изменить смету»): an open (proposed) estimate may be revised; the consumer sees the latest version.
ALTER TABLE estimate ADD COLUMN revision integer NOT NULL DEFAULT 1 CHECK (revision >= 1);
ALTER TABLE estimate ADD COLUMN revised_at timestamptz;
