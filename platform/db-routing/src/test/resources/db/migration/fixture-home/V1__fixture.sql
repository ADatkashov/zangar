-- Test fixture only; not a Home Services schema.
CREATE TABLE booking (
    id      uuid PRIMARY KEY,
    city_id uuid          NOT NULL,
    note    text          NOT NULL,
    amount  numeric(12, 2),
    meta    jsonb,
    at      timestamptz   NOT NULL DEFAULT current_timestamp
);
CREATE TABLE booking_line (
    id         uuid PRIMARY KEY,
    booking_id uuid NOT NULL REFERENCES booking (id),
    city_id    uuid NOT NULL,
    tags       text[]
);
SELECT zr_guard_table('booking', 'home', 'city_id');
SELECT zr_guard_table('booking_line', 'home', 'city_id');
