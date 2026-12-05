-- Photo evidence metadata (expand-only). The bytes live in object storage behind the PhotoStorage interface, which is OFF by default
-- (no provider is approved). A row is `requested` until the server has verified the object exists in storage, then `uploaded`.
CREATE TABLE booking_photo (
    id           uuid PRIMARY KEY,
    booking_id   uuid        NOT NULL REFERENCES booking_request (id),
    kind         text        NOT NULL CHECK (kind IN ('before','after','evidence')),
    content_type text        NOT NULL CHECK (content_type IN ('image/jpeg','image/png','image/webp')),
    size_bytes   integer     NOT NULL CHECK (size_bytes BETWEEN 1 AND 10485760),
    storage_key  text        NOT NULL UNIQUE CHECK (length(storage_key) BETWEEN 1 AND 200),
    status       text        NOT NULL DEFAULT 'requested' CHECK (status IN ('requested','uploaded')),
    uploaded_by  uuid        NOT NULL REFERENCES specialist (id),
    created_at   timestamptz NOT NULL DEFAULT current_timestamp,
    uploaded_at  timestamptz
);
CREATE INDEX idx_booking_photo_booking ON booking_photo (booking_id, created_at);
