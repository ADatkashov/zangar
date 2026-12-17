-- Beauty catalog media: private object keys only; clients receive short-lived signed view URLs.

ALTER TABLE partner ADD COLUMN logo_key text CHECK (logo_key IS NULL OR length(logo_key) BETWEEN 1 AND 500);
ALTER TABLE specialist ADD COLUMN photo_key text CHECK (photo_key IS NULL OR length(photo_key) BETWEEN 1 AND 500);

CREATE TABLE service_offer_image (
    id         uuid PRIMARY KEY,
    offer_id   uuid        NOT NULL REFERENCES service_offer (id),
    image_key  text        NOT NULL CHECK (length(image_key) BETWEEN 1 AND 500),
    revision   text        NOT NULL CHECK (revision ~ '^[a-f0-9]{12}$'),
    sort_order integer     NOT NULL DEFAULT 0,
    available  boolean     NOT NULL DEFAULT true,
    created_at timestamptz NOT NULL DEFAULT current_timestamp,
    UNIQUE (offer_id, revision)
);
CREATE INDEX idx_service_offer_image_catalog ON service_offer_image (offer_id, sort_order, id) WHERE available;
