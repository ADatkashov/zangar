-- Support requests from customers (platform capability "Support"). Expand-only. The client generates the id so a retry is idempotent.
-- A request is never deleted: Control answers it once (status open -> answered) and the customer sees the reply.
CREATE TABLE support_request (
    id            uuid PRIMARY KEY,
    owner_subject text        NOT NULL,
    category      text        NOT NULL CHECK (category IN ('order', 'payment', 'app', 'other')),
    booking_id    uuid        REFERENCES booking_request (id),
    message       text        NOT NULL CHECK (char_length(btrim(message)) BETWEEN 5 AND 1000),
    status        text        NOT NULL DEFAULT 'open' CHECK (status IN ('open', 'answered')),
    reply         text        CHECK (reply IS NULL OR char_length(btrim(reply)) BETWEEN 1 AND 1000),
    replied_at    timestamptz,
    created_at    timestamptz NOT NULL DEFAULT current_timestamp,
    CHECK ((status = 'open' AND reply IS NULL AND replied_at IS NULL) OR (status = 'answered' AND reply IS NOT NULL AND replied_at IS NOT NULL))
);
CREATE INDEX ix_support_request_owner ON support_request (owner_subject, created_at DESC);
CREATE INDEX ix_support_request_open ON support_request (created_at) WHERE status = 'open';
