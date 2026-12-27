-- Beauty completion confirmation and moderated reviews.
-- Reviews are private until Control publishes them; public ratings must count published rows only.

CREATE TABLE completion_confirmation (
    appointment_id uuid PRIMARY KEY REFERENCES appointment_request (id),
    consumer_subject text NOT NULL CHECK (length(consumer_subject) BETWEEN 1 AND 128),
    confirmed_at timestamptz NOT NULL DEFAULT current_timestamp
);

CREATE TABLE review (
    id             uuid PRIMARY KEY,
    appointment_id uuid        NOT NULL UNIQUE REFERENCES appointment_request (id),
    consumer_subject text      NOT NULL CHECK (length(consumer_subject) BETWEEN 1 AND 128),
    rating         integer     NOT NULL CHECK (rating BETWEEN 1 AND 5),
    punctual       boolean,
    quality        boolean,
    tidy           boolean,
    comment        text        CHECK (comment IS NULL OR length(comment) <= 500),
    published      boolean     NOT NULL DEFAULT false,
    published_at   timestamptz,
    created_at     timestamptz NOT NULL DEFAULT current_timestamp,
    CHECK (published = false OR published_at IS NOT NULL)
);
CREATE INDEX idx_review_published ON review (published, created_at DESC, id);
CREATE INDEX idx_review_appointment ON review (appointment_id);
