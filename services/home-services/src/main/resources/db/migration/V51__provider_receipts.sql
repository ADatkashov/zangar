-- Evidence of completed operations only. Recording a receipt never instructs a transfer.
CREATE TABLE payment_receipt (
    provider text NOT NULL,
    operation_ref text NOT NULL CHECK (length(trim(operation_ref)) BETWEEN 1 AND 128),
    intent_id uuid NOT NULL REFERENCES payment_intent(id),
    kind text NOT NULL CHECK (kind IN ('transfer','acquiring')),
    amount_tenge integer NOT NULL CHECK (amount_tenge >= 0 AND (amount_tenge > 0 OR kind='acquiring')),
    recorded_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY (provider, kind, operation_ref)
);
CREATE INDEX payment_receipt_intent ON payment_receipt(intent_id);
CREATE UNIQUE INDEX payment_receipt_final_fee ON payment_receipt(intent_id) WHERE kind='acquiring';
