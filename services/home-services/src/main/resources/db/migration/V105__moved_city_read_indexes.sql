-- ADR-024: after a city move the zr_served policies (V102) read city_id on every row a query visits
-- (docs/database/LOAD_TESTING.md). Demand counting of the popular catalogue was index-only and fell back to the heap
-- about tenfold; the column goes into its index.
-- No row changes. The index build blocks writes to booking_request for its duration.
SET LOCAL lock_timeout = '10s';

CREATE INDEX idx_booking_offer_demand ON booking_request (offer_id, created_at) INCLUDE (city_id)
    WHERE status NOT IN ('declined', 'cancelled');
DROP INDEX idx_booking_offer_created;
