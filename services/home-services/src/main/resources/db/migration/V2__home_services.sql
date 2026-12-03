-- Home Services: partners (tenants), their masters' offers and consumers' booking requests.
-- Tenant = partner. The token never carries a tenant (token contract): membership is this service's own data.
CREATE TABLE partner (
    id         uuid PRIMARY KEY,
    name       text        NOT NULL CHECK (length(name) BETWEEN 1 AND 120),
    created_at timestamptz NOT NULL DEFAULT current_timestamp
);

CREATE TABLE partner_member (
    subject    text PRIMARY KEY CHECK (length(subject) BETWEEN 1 AND 128),
    partner_id uuid        NOT NULL REFERENCES partner (id),
    created_at timestamptz NOT NULL DEFAULT current_timestamp
);

CREATE TABLE service_offer (
    id               uuid PRIMARY KEY,
    partner_id       uuid        NOT NULL REFERENCES partner (id),
    city             text        NOT NULL CHECK (city ~ '^[a-z][a-z-]{1,39}$'),
    title            text        NOT NULL CHECK (length(title) BETWEEN 1 AND 120),
    summary          text        NOT NULL CHECK (length(summary) BETWEEN 1 AND 500),
    price_from       integer     NOT NULL CHECK (price_from >= 0),
    currency         char(3)     NOT NULL DEFAULT 'KZT',
    master_name      text        NOT NULL CHECK (length(master_name) BETWEEN 1 AND 120),
    master_photo_url text        CHECK (master_photo_url ~ '^https://' AND length(master_photo_url) <= 500),
    rating           numeric(2,1) CHECK (rating BETWEEN 0 AND 5),
    reviews          integer     NOT NULL DEFAULT 0 CHECK (reviews >= 0),
    included         text        NOT NULL DEFAULT '',          -- one item per line
    work_start       time        NOT NULL DEFAULT '09:00',
    work_end         time        NOT NULL DEFAULT '20:00',
    slot_minutes     integer     NOT NULL DEFAULT 60 CHECK (slot_minutes BETWEEN 15 AND 480),
    active           boolean     NOT NULL DEFAULT true,
    created_at       timestamptz NOT NULL DEFAULT current_timestamp,
    CHECK (work_end > work_start)
);
CREATE INDEX idx_offer_city ON service_offer (city) WHERE active;
CREATE INDEX idx_offer_partner ON service_offer (partner_id);

CREATE TABLE booking_request (
    id               uuid PRIMARY KEY,
    offer_id         uuid        NOT NULL REFERENCES service_offer (id),
    partner_id       uuid        NOT NULL REFERENCES partner (id),   -- tenant, copied from the offer on insert
    consumer_subject text        NOT NULL,
    slot_start       timestamptz NOT NULL,
    street           text        NOT NULL CHECK (length(street) BETWEEN 1 AND 200),
    apartment        text        NOT NULL CHECK (length(apartment) BETWEEN 1 AND 20),
    note             text        CHECK (length(note) <= 500),
    status           text        NOT NULL CHECK (status IN ('pending', 'confirmed', 'declined', 'cancelled')),
    idempotency_key  text        NOT NULL,
    created_at       timestamptz NOT NULL DEFAULT current_timestamp,
    updated_at       timestamptz NOT NULL DEFAULT current_timestamp
);
-- One live request per offer slot: double booking is impossible even under concurrent submits.
CREATE UNIQUE INDEX uq_booking_live_slot ON booking_request (offer_id, slot_start) WHERE status IN ('pending', 'confirmed');
CREATE UNIQUE INDEX uq_booking_idempotency ON booking_request (consumer_subject, idempotency_key);
CREATE INDEX idx_booking_consumer ON booking_request (consumer_subject, created_at DESC);
CREATE INDEX idx_booking_partner ON booking_request (partner_id, status, created_at DESC);
