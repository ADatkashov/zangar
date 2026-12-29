-- Test fixture only; not a Beauty schema.
CREATE TABLE appointment (
    id      uuid PRIMARY KEY,
    city_id uuid NOT NULL,
    note    text NOT NULL
);
SELECT zr_guard_table('appointment', 'beauty', 'city_id');
