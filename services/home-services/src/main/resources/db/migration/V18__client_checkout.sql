-- Client order checkout. Expand-only: new columns are nullable or defaulted, nothing is dropped, retyped or rewritten.
-- The order stays a booking_request (the existing Order Lifecycle); this adds what the checkout collects.

-- Human order number "Z-100001". The sequence is not a secret: access to an order is always checked by owner/tenant, never by number.
CREATE SEQUENCE order_number_seq START 100001;

ALTER TABLE booking_request
    ADD COLUMN order_number     text,
    ADD COLUMN urgent           boolean NOT NULL DEFAULT false,
    ADD COLUMN materials_needed boolean NOT NULL DEFAULT false,
    -- Price snapshot, copied by the server from the offer at creation. NULL on rows created before checkout existed.
    ADD COLUMN price_type       text CHECK (price_type IN ('fixed', 'from', 'negotiable', 'after_diagnostics')),
    ADD COLUMN price_from       integer CHECK (price_from >= 0),
    ADD COLUMN currency         char(3),
    ADD COLUMN latitude         double precision CHECK (latitude BETWEEN -90 AND 90),
    ADD COLUMN longitude        double precision CHECK (longitude BETWEEN -180 AND 180),
    ADD COLUMN entrance         text CHECK (char_length(entrance) <= 20),
    ADD COLUMN floor            text CHECK (char_length(floor) <= 20),
    ADD COLUMN address_comment  text CHECK (char_length(address_comment) <= 300),
    ADD CONSTRAINT booking_coordinates_pair CHECK ((latitude IS NULL) = (longitude IS NULL));

UPDATE booking_request b SET order_number = 'Z-' || n.num
FROM (SELECT id, nextval('order_number_seq') AS num FROM booking_request ORDER BY created_at, id) n WHERE n.id = b.id;
ALTER TABLE booking_request ALTER COLUMN order_number SET DEFAULT ('Z-' || nextval('order_number_seq'));
ALTER TABLE booking_request ALTER COLUMN order_number SET NOT NULL;
CREATE UNIQUE INDEX uq_booking_order_number ON booking_request (order_number);

-- Photos of the problem, uploaded by the customer. Kept apart from booking_photo (the master's evidence of the work).
-- booking_id is NULL while the photo belongs to an unfinished checkout and is only visible to its owner.
CREATE TABLE order_photo (
    id            uuid PRIMARY KEY,
    owner_subject text        NOT NULL CHECK (length(owner_subject) BETWEEN 1 AND 128),
    booking_id    uuid        REFERENCES booking_request (id),
    content_type  text        NOT NULL CHECK (content_type IN ('image/jpeg', 'image/png', 'image/webp')),
    size_bytes    integer     NOT NULL CHECK (size_bytes BETWEEN 1 AND 10485760),
    storage_key   text        NOT NULL UNIQUE CHECK (length(storage_key) BETWEEN 1 AND 200),
    status        text        NOT NULL DEFAULT 'requested' CHECK (status IN ('requested', 'uploaded')),
    created_at    timestamptz NOT NULL DEFAULT current_timestamp,
    uploaded_at   timestamptz
);
CREATE INDEX idx_order_photo_owner_open ON order_photo (owner_subject, created_at) WHERE booking_id IS NULL;
CREATE INDEX idx_order_photo_booking ON order_photo (booking_id, created_at) WHERE booking_id IS NOT NULL;

-- Unfinished checkout, one per customer and service, so the flow survives an app restart. The payload is opaque client state
-- (chosen day/slot, text, flags, address, photo ids); nothing in it is trusted when the order is created.
CREATE TABLE order_draft (
    owner_subject text        NOT NULL CHECK (length(owner_subject) BETWEEN 1 AND 128),
    offer_id      uuid        NOT NULL REFERENCES service_offer (id),
    payload       jsonb       NOT NULL CHECK (jsonb_typeof(payload) = 'object' AND pg_column_size(payload) <= 16384),
    updated_at    timestamptz NOT NULL DEFAULT current_timestamp,
    PRIMARY KEY (owner_subject, offer_id)
);

-- Saved addresses keep the point on the map and the entrance details.
ALTER TABLE user_address
    ADD COLUMN latitude  double precision CHECK (latitude BETWEEN -90 AND 90),
    ADD COLUMN longitude double precision CHECK (longitude BETWEEN -180 AND 180),
    ADD COLUMN entrance  text CHECK (char_length(entrance) <= 20),
    ADD COLUMN floor     text CHECK (char_length(floor) <= 20),
    ADD COLUMN comment   text CHECK (char_length(comment) <= 300),
    ADD CONSTRAINT user_address_coordinates_pair CHECK ((latitude IS NULL) = (longitude IS NULL));

-- Where a city is: an orders address must lie inside its city's box (a coarse server-side check; a polygon can replace it later).
ALTER TABLE city
    ADD COLUMN south double precision,
    ADD COLUMN west  double precision,
    ADD COLUMN north double precision,
    ADD COLUMN east  double precision,
    ADD COLUMN center_lat double precision,
    ADD COLUMN center_lon double precision;
UPDATE city SET south = 43.12, west = 76.72, north = 43.42, east = 77.17, center_lat = 43.2389, center_lon = 76.8897 WHERE slug = 'almaty';
