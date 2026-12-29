-- Visits the salon enters itself (phone call, walk-in). consumer_subject of such a visit is synthetic
-- ('walkin:<partner>:<idempotency key>'): there is no account behind it, and reports must not count it as a client.
SET LOCAL lock_timeout = '10s';

ALTER TABLE appointment_request
    ADD COLUMN source text NOT NULL DEFAULT 'app' CHECK (source IN ('app', 'salon'));
