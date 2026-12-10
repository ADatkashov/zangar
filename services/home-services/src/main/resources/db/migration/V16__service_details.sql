-- Client service details screen. Expand-only: new nullable/defaulted columns and new tables; nothing is dropped, retyped or rewritten.
-- A "service" is a service_offer. Localised title/summary fall back to the existing (Russian) text when a translation is missing.

ALTER TABLE service_offer
    ADD COLUMN title_kk       text CHECK (char_length(btrim(title_kk)) BETWEEN 1 AND 120),
    ADD COLUMN title_en       text CHECK (char_length(btrim(title_en)) BETWEEN 1 AND 120),
    ADD COLUMN summary_kk     text CHECK (char_length(btrim(summary_kk)) BETWEEN 1 AND 500),
    ADD COLUMN summary_en     text CHECK (char_length(btrim(summary_en)) BETWEEN 1 AND 500),
    -- How price_from is to be read. Existing offers keep their meaning: "from".
    ADD COLUMN price_type     text NOT NULL DEFAULT 'from' CHECK (price_type IN ('fixed', 'from', 'negotiable', 'after_diagnostics')),
    -- NULL = the service has no warranty. The client never shows a warranty that is not stored here.
    ADD COLUMN warranty_months integer CHECK (warranty_months BETWEEN 1 AND 120),
    -- true once the partner replaced the localised content, so an explicitly emptied works list does not fall back to the legacy text.
    ADD COLUMN content_managed boolean NOT NULL DEFAULT false;

-- Gallery. A revision is part of the object key, so a new upload never overwrites a published object. available=false hides an image
-- without deleting it. The lowest sort_order of the available images is the main photo.
CREATE TABLE service_offer_image (
    id         uuid PRIMARY KEY,
    offer_id   uuid        NOT NULL REFERENCES service_offer (id),
    image_key  text        NOT NULL CHECK (length(image_key) <= 200),
    revision   text        NOT NULL CHECK (revision ~ '^[a-f0-9]{12}$'),
    sort_order integer     NOT NULL CHECK (sort_order >= 0),
    available  boolean     NOT NULL DEFAULT true,
    created_at timestamptz NOT NULL DEFAULT current_timestamp,
    UNIQUE (offer_id, revision),
    UNIQUE (image_key)
);
CREATE INDEX idx_offer_image_offer ON service_offer_image (offer_id, sort_order) WHERE available;

-- What the service includes (one row per work item). The legacy service_offer.included text stays as the fallback for offers without rows.
CREATE TABLE offer_work (
    id         uuid PRIMARY KEY,
    offer_id   uuid        NOT NULL REFERENCES service_offer (id),
    title_ru   text        NOT NULL CHECK (char_length(btrim(title_ru)) BETWEEN 1 AND 160),
    title_kk   text        CHECK (char_length(btrim(title_kk)) BETWEEN 1 AND 160),
    title_en   text        CHECK (char_length(btrim(title_en)) BETWEEN 1 AND 160),
    sort_order integer     NOT NULL CHECK (sort_order >= 0),
    active     boolean     NOT NULL DEFAULT true,
    created_at timestamptz NOT NULL DEFAULT current_timestamp
);
CREATE UNIQUE INDEX uq_offer_work_position ON offer_work (offer_id, sort_order) WHERE active;

-- Public master profile of a specialist. Verification is set by Control only; it is false until then.
ALTER TABLE specialist
    ADD COLUMN specialty_ru      text CHECK (char_length(btrim(specialty_ru)) BETWEEN 1 AND 80),
    ADD COLUMN specialty_kk      text CHECK (char_length(btrim(specialty_kk)) BETWEEN 1 AND 80),
    ADD COLUMN specialty_en      text CHECK (char_length(btrim(specialty_en)) BETWEEN 1 AND 80),
    ADD COLUMN experience_years  integer CHECK (experience_years BETWEEN 0 AND 60),
    ADD COLUMN photo_key         text CHECK (length(photo_key) <= 200),
    ADD COLUMN verified          boolean NOT NULL DEFAULT false;

-- Which specialists perform an offer. active=false unlinks without deleting history.
CREATE TABLE offer_specialist (
    offer_id      uuid    NOT NULL REFERENCES service_offer (id),
    specialist_id uuid    NOT NULL REFERENCES specialist (id),
    active        boolean NOT NULL DEFAULT true,
    created_at    timestamptz NOT NULL DEFAULT current_timestamp,
    PRIMARY KEY (offer_id, specialist_id)
);
CREATE INDEX idx_offer_specialist_specialist ON offer_specialist (specialist_id);

-- Master rating = published reviews of completed jobs done by that specialist.
CREATE INDEX idx_booking_specialist_completed ON booking_request (specialist_id) WHERE status = 'completed';
