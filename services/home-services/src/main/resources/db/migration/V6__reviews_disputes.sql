-- Reviews and disputes (expand-only: new tables). A consumer reviews a completed job once; a consumer may open a dispute on a
-- completed job; Control resolves it. One open dispute per booking is enforced by the database.
CREATE TABLE review (
    id               uuid PRIMARY KEY,
    booking_id       uuid        NOT NULL UNIQUE REFERENCES booking_request (id),
    consumer_subject text        NOT NULL,
    rating           integer     NOT NULL CHECK (rating BETWEEN 1 AND 5),
    comment          text        CHECK (length(comment) <= 1000),
    created_at       timestamptz NOT NULL DEFAULT current_timestamp
);

CREATE TABLE dispute (
    id               uuid PRIMARY KEY,
    booking_id       uuid        NOT NULL REFERENCES booking_request (id),
    consumer_subject text        NOT NULL,
    reason           text        NOT NULL CHECK (reason IN ('price','quality','no_show','damage','other')),
    description      text        NOT NULL CHECK (length(description) BETWEEN 1 AND 1000),
    status           text        NOT NULL DEFAULT 'open' CHECK (status IN ('open','resolved','rejected')),
    resolution       text        CHECK (length(resolution) <= 1000),
    resolved_by      text,
    created_at       timestamptz NOT NULL DEFAULT current_timestamp,
    resolved_at      timestamptz
);
CREATE INDEX idx_dispute_booking ON dispute (booking_id, created_at);
CREATE INDEX idx_dispute_status ON dispute (status, created_at);
CREATE UNIQUE INDEX uq_dispute_open ON dispute (booking_id) WHERE status = 'open';
