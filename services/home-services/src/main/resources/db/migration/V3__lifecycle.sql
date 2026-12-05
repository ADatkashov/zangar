-- Home Services lifecycle v1 (expand-only for the data; the status CHECK is widened, never narrowed).
-- Adds: specialists (a partner's field staff, linked to a Keycloak subject by Control), assignment, the order state machine
-- states and an append-only audit trail of every status change.

CREATE TABLE specialist (
    id         uuid PRIMARY KEY,
    partner_id uuid        NOT NULL REFERENCES partner (id),
    subject    text        UNIQUE CHECK (length(subject) BETWEEN 1 AND 128),   -- NULL until Control links the Keycloak user
    name       text        NOT NULL CHECK (length(name) BETWEEN 1 AND 120),
    active     boolean     NOT NULL DEFAULT true,
    created_at timestamptz NOT NULL DEFAULT current_timestamp
);
CREATE INDEX idx_specialist_partner ON specialist (partner_id) WHERE active;

ALTER TABLE booking_request DROP CONSTRAINT booking_request_status_check;
ALTER TABLE booking_request ADD CONSTRAINT booking_request_status_check CHECK (status IN
    ('pending','confirmed','declined','cancelled','assigned','accepted','en_route','arrived','in_progress','completed'));
ALTER TABLE booking_request
    ADD COLUMN version       integer NOT NULL DEFAULT 0,
    ADD COLUMN specialist_id uuid REFERENCES specialist (id),
    ADD COLUMN started_at    timestamptz,
    ADD COLUMN completed_at  timestamptz;

-- A slot stays occupied from request until the work is finished; completed/cancelled/declined release it.
CREATE UNIQUE INDEX uq_booking_live_slot_v2 ON booking_request (offer_id, slot_start)
    WHERE status IN ('pending','confirmed','assigned','accepted','en_route','arrived','in_progress');
DROP INDEX uq_booking_live_slot;
CREATE INDEX idx_booking_specialist ON booking_request (specialist_id, slot_start) WHERE specialist_id IS NOT NULL;

CREATE TABLE booking_event (
    id           bigserial PRIMARY KEY,
    booking_id   uuid        NOT NULL REFERENCES booking_request (id),
    actor_role   text        NOT NULL CHECK (actor_role IN ('consumer','business','pro','control','system')),
    actor_subject text       NOT NULL,
    action       text        NOT NULL CHECK (length(action) BETWEEN 1 AND 40),
    from_status  text,
    to_status    text        NOT NULL,
    detail       text        CHECK (length(detail) <= 300),
    created_at   timestamptz NOT NULL DEFAULT current_timestamp
);
CREATE INDEX idx_booking_event_booking ON booking_event (booking_id, id);

-- Existing rows get a creation event so every request has a complete history.
INSERT INTO booking_event (booking_id, actor_role, actor_subject, action, from_status, to_status, created_at)
SELECT id, 'consumer', consumer_subject, 'create', NULL, 'pending', created_at FROM booking_request;

-- A specialist cannot hold two active jobs at the same start time (concurrent assignment is decided by the database).
CREATE UNIQUE INDEX uq_specialist_live_slot ON booking_request (specialist_id, slot_start)
    WHERE specialist_id IS NOT NULL AND status IN ('assigned','accepted','en_route','arrived','in_progress');
