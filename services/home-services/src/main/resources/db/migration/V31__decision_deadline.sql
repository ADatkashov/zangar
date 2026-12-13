-- B1: every new request gets a server-owned decision deadline (30 minutes from creation);
-- the sweeper auto-declines still-pending requests past it. Existing pendings get a fresh
-- 30-minute grace window from this migration instead of expiring instantly on deploy.
ALTER TABLE booking_request ADD COLUMN decision_deadline_at timestamptz;
UPDATE booking_request SET decision_deadline_at = clock_timestamp() + interval '30 minutes'
WHERE status = 'pending' AND decision_deadline_at IS NULL;
CREATE INDEX booking_request_pending_deadline_idx ON booking_request (decision_deadline_at) WHERE status = 'pending';

-- B5: the category of a cancellation, visible to the partner and the specialist. The consumer's
-- free-text reason stays on the cancel event detail (consumer + Control only) and never lands here.
ALTER TABLE booking_request ADD COLUMN cancel_reason_category text
    CHECK (cancel_reason_category IS NULL OR cancel_reason_category IN
        ('changed_plans', 'wrong_time_or_address', 'price', 'specialist_request', 'no_longer_needed', 'other'));
