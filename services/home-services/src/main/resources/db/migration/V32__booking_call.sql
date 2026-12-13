-- B2: platform-mediated call sessions. A partner requests a call to the booking's customer;
-- the provider connects them without either side seeing the other's phone number. No phone
-- numbers are stored here: only who asked, for which booking, and the provider session state.
CREATE TABLE booking_call_session (
    id              uuid PRIMARY KEY,
    booking_id      uuid NOT NULL REFERENCES booking_request (id),
    partner_id      uuid NOT NULL REFERENCES partner (id),
    initiated_by    text NOT NULL,
    provider        text NOT NULL CHECK (provider IN ('mock')),
    status          text NOT NULL CHECK (status IN ('requested')),
    created_at      timestamptz NOT NULL DEFAULT current_timestamp,
    expires_at      timestamptz NOT NULL
);
CREATE INDEX booking_call_session_booking_idx ON booking_call_session (booking_id, expires_at DESC);
