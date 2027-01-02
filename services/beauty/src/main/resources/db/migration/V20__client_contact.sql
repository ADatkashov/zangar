-- Owner decision 2026-12-29: a salon may see the client's name and MASKED phone to serve its booking. A snapshot of
-- the booking, additive and nullable. The full number is never stored: the check admits only the masked form.
SET LOCAL lock_timeout = '10s';

ALTER TABLE appointment_request
    ADD COLUMN client_name text CHECK (client_name IS NULL OR length(btrim(client_name)) BETWEEN 1 AND 120),
    ADD COLUMN client_phone_masked text CHECK (client_phone_masked IS NULL
        OR client_phone_masked ~ '^\+[0-9] \*\*\* \*\*\* [0-9]{2} [0-9]{2}$'),
    -- 'account': read from the client's own sign-in (verified phone only); 'salon': typed by the salon, unverified.
    ADD COLUMN client_contact_source text CHECK (client_contact_source IS NULL OR client_contact_source IN ('account', 'salon'));

CREATE INDEX idx_appointment_client_contact ON appointment_request (slot_end) WHERE client_contact_source IS NOT NULL;
