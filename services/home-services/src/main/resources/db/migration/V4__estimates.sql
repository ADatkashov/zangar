-- Estimates and extra work (price approval). Expand-only: a new table, nothing existing changes.
-- The specialist proposes an amount during the visit; the consumer approves or rejects it; the business can read it.
-- A booking has at most one open (proposed) estimate; the database decides concurrent proposals.

CREATE TABLE estimate (
    id            uuid PRIMARY KEY,
    booking_id    uuid        NOT NULL REFERENCES booking_request (id),
    kind          text        NOT NULL CHECK (kind IN ('estimate','extra')),
    title         text        NOT NULL CHECK (length(title) BETWEEN 1 AND 120),
    amount_tenge  integer     NOT NULL CHECK (amount_tenge BETWEEN 1 AND 10000000),
    note          text        CHECK (length(note) <= 500),
    status        text        NOT NULL DEFAULT 'proposed' CHECK (status IN ('proposed','approved','rejected','withdrawn')),
    proposed_by   uuid        NOT NULL REFERENCES specialist (id),
    created_at    timestamptz NOT NULL DEFAULT current_timestamp,
    decided_at    timestamptz
);
CREATE INDEX idx_estimate_booking ON estimate (booking_id, created_at);
CREATE UNIQUE INDEX uq_estimate_open ON estimate (booking_id) WHERE status = 'proposed';
