-- New publication transitions only. No inferred actors or dates for pre-existing reviews.
CREATE TABLE review_moderation_event (
    id bigserial PRIMARY KEY,
    review_id uuid NOT NULL REFERENCES review (id),
    actor_subject text NOT NULL CHECK (btrim(actor_subject) <> ''),
    published boolean NOT NULL,
    created_at timestamptz NOT NULL DEFAULT clock_timestamp()
);
CREATE INDEX idx_review_moderation_event_recent ON review_moderation_event (review_id, id DESC);
