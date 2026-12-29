-- One-time owner decision (2026-12-29) on the orders V89 left without a city because it could not be proven: those OLD
-- orders, and everything below them, belong to Almaty. This is history repair only. It is not a default: new orders keep
-- taking the city of their service, and city_key_backfill() still never guesses. Determined cities are not changed.
SET LOCAL lock_timeout = '10s';

DO $$
DECLARE
    by_service bigint;
    orders bigint;
    dependants bigint;
    assigned text;
BEGIN
    -- Everything provable first, then the decision for what is left, then its children.
    PERFORM city_key_backfill();
    -- A service never edited since the order still has the order's city, even when the map point falls outside that
    -- city's box (the box is approximate and booking does not enforce it): such an order's city can be determined.
    UPDATE booking_request b SET city_id = o.city_id FROM service_offer o
    WHERE o.id = b.offer_id AND b.city_id IS NULL AND o.city_id IS NOT NULL
      AND NOT EXISTS (SELECT 1 FROM control_configuration_event e WHERE e.resource_id = o.id::text
                      AND e.action = 'service.update' AND e.created_at > b.created_at);
    GET DIAGNOSTICS by_service = ROW_COUNT;
    WITH defaulted AS (
        UPDATE booking_request SET city_id = (SELECT id FROM city WHERE slug = 'almaty') WHERE city_id IS NULL
        RETURNING id)
    SELECT count(*), string_agg(id::text, ',') INTO orders, assigned FROM defaulted;
    dependants := city_key_backfill();
    IF EXISTS (SELECT 1 FROM booking_request WHERE city_id IS NULL) THEN
        RAISE EXCEPTION 'orders without a city remain';
    END IF;
    RAISE NOTICE 'old orders resolved by their unchanged service: %, assigned to Almaty: %, dependent rows filled: %',
        by_service, orders, dependants;
    -- Kept in the migration log so a wrong assignment can be traced and corrected.
    RAISE NOTICE 'orders assigned to Almaty: %', coalesce(assigned, 'none');
END;
$$;
