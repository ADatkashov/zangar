-- Beauty notifications are derived from real appointment events written by someone else.
-- Only the per-subject read marker is stored: the highest event id the user has seen.
CREATE TABLE user_notification_state (
    subject            text PRIMARY KEY CHECK (length(subject) BETWEEN 1 AND 128),
    last_read_event_id bigint      NOT NULL DEFAULT 0 CHECK (last_read_event_id >= 0),
    updated_at         timestamptz NOT NULL DEFAULT current_timestamp
);
