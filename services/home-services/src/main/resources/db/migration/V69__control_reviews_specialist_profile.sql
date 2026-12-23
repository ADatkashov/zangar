-- Control reviews: complaints, replies, moderation reason; specialist documents. Expand-only.
ALTER TABLE review_moderation_event ADD COLUMN reason text CHECK (reason IS NULL OR char_length(btrim(reason)) BETWEEN 1 AND 300);

-- A business complains about a review of one of its own orders; Control works the complaint.
CREATE TABLE review_complaint (
    id               uuid PRIMARY KEY,
    seq              bigint GENERATED ALWAYS AS IDENTITY UNIQUE,
    review_id        uuid        NOT NULL REFERENCES review (id),
    partner_id       uuid        NOT NULL REFERENCES partner (id),
    reporter_subject text        NOT NULL CHECK (btrim(reporter_subject) <> ''),
    reason           text        NOT NULL CHECK (reason IN ('inaccurate', 'abusive', 'not_real', 'not_order', 'extortion', 'other')),
    priority         text        NOT NULL CHECK (priority IN ('high', 'medium', 'low')),
    comment          text        CHECK (comment IS NULL OR char_length(btrim(comment)) BETWEEN 1 AND 500),
    status           text        NOT NULL DEFAULT 'new' CHECK (status IN ('new', 'in_work', 'resolved', 'rejected')),
    resolution       text        CHECK (resolution IS NULL OR char_length(btrim(resolution)) BETWEEN 1 AND 500),
    decided_by       text,
    decided_at       timestamptz,
    created_at       timestamptz NOT NULL DEFAULT current_timestamp,
    CHECK (status IN ('resolved', 'rejected') OR decided_at IS NULL)
);
-- One open complaint per review and partner.
CREATE UNIQUE INDEX review_complaint_open ON review_complaint (review_id, partner_id) WHERE status IN ('new', 'in_work');
CREATE INDEX review_complaint_queue ON review_complaint (status, created_at DESC);

-- Replies under a review (a thread). Rows are never edited or deleted.
CREATE TABLE review_reply (
    id             uuid PRIMARY KEY,
    review_id      uuid        NOT NULL REFERENCES review (id),
    author_role    text        NOT NULL CHECK (author_role IN ('control', 'business')),
    author_subject text        NOT NULL CHECK (btrim(author_subject) <> ''),
    body           text        NOT NULL CHECK (char_length(btrim(body)) BETWEEN 1 AND 1000),
    created_at     timestamptz NOT NULL DEFAULT current_timestamp
);
CREATE INDEX review_reply_thread ON review_reply (review_id, created_at);

-- Documents Control checks for a specialist. Intake (uploads) belongs to the Pro app and is not part of this migration.
CREATE TABLE specialist_document (
    id            uuid PRIMARY KEY,
    specialist_id uuid        NOT NULL REFERENCES specialist (id),
    kind          text        NOT NULL CHECK (kind ~ '^[a-z][a-z_]{1,39}$'),
    status        text        NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'approved', 'rejected')),
    decided_by    text,
    decided_at    timestamptz,
    created_at    timestamptz NOT NULL DEFAULT current_timestamp
);
CREATE INDEX specialist_document_specialist ON specialist_document (specialist_id, created_at);
