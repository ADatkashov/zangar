-- Client order management: review criteria and review photos. Additive and backward compatible: existing rows keep working
-- (criteria default to "not selected"), existing endpoints keep their shapes.

ALTER TABLE review
    ADD COLUMN punctual boolean NOT NULL DEFAULT false,
    ADD COLUMN quality  boolean NOT NULL DEFAULT false,
    ADD COLUMN tidy     boolean NOT NULL DEFAULT false;

-- Photos of a review. A separate table from the master's evidence (booking_photo) and from the customer's problem photos (order_photo):
-- the three kinds never mix. A photo belongs to its owner until the review is created, then to that review.
CREATE TABLE review_photo (
    id            uuid PRIMARY KEY,
    owner_subject text        NOT NULL CHECK (length(owner_subject) BETWEEN 1 AND 128),
    review_id     uuid        REFERENCES review (id),
    content_type  text        NOT NULL CHECK (content_type IN ('image/jpeg', 'image/png', 'image/webp')),
    size_bytes    integer     NOT NULL CHECK (size_bytes BETWEEN 1 AND 10485760),
    storage_key   text        NOT NULL UNIQUE CHECK (length(storage_key) BETWEEN 1 AND 200),
    status        text        NOT NULL DEFAULT 'requested' CHECK (status IN ('requested', 'uploaded')),
    created_at    timestamptz NOT NULL DEFAULT current_timestamp,
    uploaded_at   timestamptz
);
CREATE INDEX idx_review_photo_owner_open ON review_photo (owner_subject, created_at) WHERE review_id IS NULL;
CREATE INDEX idx_review_photo_review ON review_photo (review_id, created_at) WHERE review_id IS NOT NULL;

-- The order list filters by customer and status, newest first.
CREATE INDEX idx_booking_consumer_created ON booking_request (consumer_subject, created_at DESC, id DESC);
