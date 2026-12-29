-- One-time owner decision (2026-12-29) on the orders V89 left without a city because it could not be proven: those OLD
-- orders, and everything below them, belong to Almaty. This is history repair only. It is not a default: new orders keep
-- taking the city of their service, and city_key_backfill() still never guesses. Determined cities are not changed.
SET LOCAL lock_timeout = '10s';

DO $$
DECLARE
    orders bigint;
    dependants bigint;
BEGIN
    -- Everything provable first, then the decision for what is left, then its children.
    PERFORM city_key_backfill();
    UPDATE booking_request SET city_id = (SELECT id FROM city WHERE slug = 'almaty') WHERE city_id IS NULL;
    GET DIAGNOSTICS orders = ROW_COUNT;
    dependants := city_key_backfill();
    IF EXISTS (SELECT 1 FROM booking_request WHERE city_id IS NULL) THEN
        RAISE EXCEPTION 'orders without a city remain';
    END IF;
    RAISE NOTICE 'old orders assigned to Almaty: %, dependent rows filled: %', orders, dependants;
END;
$$;
