-- Client profile: avatar and self-service account deletion. Expand-only: two new tables, owner = token subject.

-- At most one confirmed avatar and one pending upload per user. The object itself lives in the private photo bucket.
CREATE TABLE user_avatar (
    id           uuid PRIMARY KEY,
    subject      text        NOT NULL CHECK (length(subject) BETWEEN 1 AND 128),
    content_type text        NOT NULL CHECK (content_type IN ('image/jpeg', 'image/png', 'image/webp')),
    size_bytes   integer     NOT NULL CHECK (size_bytes BETWEEN 1 AND 10485760),
    storage_key  text        NOT NULL UNIQUE CHECK (length(storage_key) BETWEEN 1 AND 200),
    status       text        NOT NULL DEFAULT 'requested' CHECK (status IN ('requested', 'uploaded')),
    created_at   timestamptz NOT NULL DEFAULT current_timestamp,
    UNIQUE (subject, status)
);

-- One row per user, never deleted: it records that a deletion was asked for, withdrawn or carried out.
CREATE TABLE account_deletion_request (
    subject         text PRIMARY KEY CHECK (length(subject) BETWEEN 1 AND 128),
    status          text        NOT NULL CHECK (status IN ('pending', 'cancelled', 'completed')),
    requested_at    timestamptz NOT NULL,
    scheduled_for   timestamptz NOT NULL,
    last_attempt_at timestamptz,
    cancelled_at    timestamptz,
    completed_at    timestamptz
);
CREATE INDEX idx_account_deletion_due ON account_deletion_request (scheduled_for) WHERE status = 'pending';
