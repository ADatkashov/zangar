-- Customer confirmation of a completed job (expand-only: a new insert-only table). One confirmation per job, written by the consumer who
-- owns the request. A refusal is not modelled here: the customer opens a dispute instead (V6).
CREATE TABLE completion_confirmation (
    booking_id       uuid PRIMARY KEY REFERENCES booking_request (id),
    consumer_subject text        NOT NULL,
    confirmed_at     timestamptz NOT NULL DEFAULT current_timestamp
);
