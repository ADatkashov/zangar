-- Notifications are derived from real booking events (booking_event) of the user's own requests, written by someone else.
-- Only the read marker is stored: the highest event id the user has seen. Expand-only; owner = token subject.
CREATE TABLE user_notification_state (
    subject            text PRIMARY KEY,
    last_read_event_id bigint      NOT NULL DEFAULT 0,
    updated_at         timestamptz NOT NULL DEFAULT current_timestamp
);
