-- Dispute and support threads (stage 11, queue item 5): append-only message threads with photo attachments.
-- A dispute thread runs between the consumer and Control (the platform team); chat with the master stays out of
-- the contract. A support thread reopens on a consumer reply and is answered again by Control. Thread photos
-- are their own silo (like review photos): reserved against one dispute or one support request, then attached
-- atomically to exactly one message. Messages are immutable and client-identified so a retry replays.

-- The consumer may withdraw an open dispute; decided disputes keep their previous statuses.
ALTER TABLE dispute DROP CONSTRAINT dispute_status_check;
ALTER TABLE dispute ADD CONSTRAINT dispute_status_check CHECK (status IN ('open', 'resolved', 'rejected', 'cancelled'));

CREATE TABLE dispute_message (
    id             uuid PRIMARY KEY,
    dispute_id     uuid        NOT NULL REFERENCES dispute (id),
    author_role    text        NOT NULL CHECK (author_role IN ('consumer', 'control')),
    author_subject text        NOT NULL CHECK (length(author_subject) BETWEEN 1 AND 128),
    body           text        NOT NULL CHECK (char_length(btrim(body)) BETWEEN 1 AND 1000),
    created_at     timestamptz NOT NULL DEFAULT current_timestamp
);
CREATE INDEX idx_dispute_message_thread ON dispute_message (dispute_id, created_at, id);

CREATE TABLE support_message (
    id             uuid PRIMARY KEY,
    support_id     uuid        NOT NULL REFERENCES support_request (id),
    author_role    text        NOT NULL CHECK (author_role IN ('consumer', 'control')),
    author_subject text        NOT NULL CHECK (length(author_subject) BETWEEN 1 AND 128),
    body           text        NOT NULL CHECK (char_length(btrim(body)) BETWEEN 1 AND 1000),
    created_at     timestamptz NOT NULL DEFAULT current_timestamp
);
CREATE INDEX idx_support_message_thread ON support_message (support_id, created_at, id);

-- Photos attached to thread messages. Exactly one context (a dispute or a support request); the message link is
-- set atomically when the message is created. Unattached reservations expire like the other photo kinds.
CREATE TABLE thread_photo (
    id                  uuid PRIMARY KEY,
    owner_subject       text        NOT NULL CHECK (length(owner_subject) BETWEEN 1 AND 128),
    dispute_id          uuid        REFERENCES dispute (id),
    support_request_id  uuid        REFERENCES support_request (id),
    dispute_message_id  uuid        REFERENCES dispute_message (id),
    support_message_id  uuid        REFERENCES support_message (id),
    content_type        text        NOT NULL CHECK (content_type IN ('image/jpeg', 'image/png', 'image/webp')),
    size_bytes          integer     NOT NULL CHECK (size_bytes BETWEEN 1 AND 10485760),
    storage_key         text        NOT NULL UNIQUE CHECK (length(storage_key) BETWEEN 1 AND 200),
    status              text        NOT NULL DEFAULT 'requested' CHECK (status IN ('requested', 'uploaded')),
    created_at          timestamptz NOT NULL DEFAULT current_timestamp,
    uploaded_at         timestamptz,
    CHECK ((dispute_id IS NOT NULL) <> (support_request_id IS NOT NULL)),
    CHECK (dispute_message_id IS NULL OR support_message_id IS NULL)
);
CREATE INDEX idx_thread_photo_dispute_open ON thread_photo (owner_subject, dispute_id, created_at) WHERE dispute_id IS NOT NULL AND dispute_message_id IS NULL;
CREATE INDEX idx_thread_photo_support_open ON thread_photo (owner_subject, support_request_id, created_at) WHERE support_request_id IS NOT NULL AND support_message_id IS NULL;
CREATE INDEX idx_thread_photo_dispute_message ON thread_photo (dispute_message_id, created_at) WHERE dispute_message_id IS NOT NULL;
CREATE INDEX idx_thread_photo_support_message ON thread_photo (support_message_id, created_at) WHERE support_message_id IS NOT NULL;
