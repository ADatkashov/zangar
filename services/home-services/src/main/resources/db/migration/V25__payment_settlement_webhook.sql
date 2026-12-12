-- Payments sandbox/settlement (stage 9 follow-up): a simulated settlement ledger and webhook dedupe.
-- Amounts stay integer tenge, server-computed. Settlement rows are accounting records created when a
-- payment succeeds (and clawed back on refund); they never move money by themselves -- a real PSP
-- payout replaces the provider, this ledger stays. payment_event gains the provider's event id so a
-- replayed webhook is applied at most once.

ALTER TABLE payment_event ADD COLUMN provider_event_id text CHECK (provider_event_id IS NULL OR length(provider_event_id) BETWEEN 1 AND 128);
CREATE UNIQUE INDEX payment_event_provider_event_uq ON payment_event (provider_event_id) WHERE provider_event_id IS NOT NULL;

-- Append-only settlement legs. kind decides the direction and the recipient:
--   partner_payable       (+amount) -> the fulfilling partner (partner_id NOT NULL)
--   partner_clawback      (+amount) -> taken back from the partner on a refund (partner_id NOT NULL)
--   platform_commission   (+amount) -> ZANGAR platform revenue (partner_id NULL)
-- Net partner payable = partner_payable - partner_clawback; net commission = platform_commission.
-- The partner is the tenant that owns the order (booking_request.partner_id).
CREATE TABLE payment_settlement (
    id             uuid PRIMARY KEY,
    intent_id      uuid NOT NULL REFERENCES payment_intent (id),
    partner_id     uuid REFERENCES partner (id),
    kind           text NOT NULL CHECK (kind IN ('partner_payable', 'partner_clawback', 'platform_commission')),
    amount_tenge   integer NOT NULL CHECK (amount_tenge > 0),
    currency       text NOT NULL DEFAULT 'KZT' CHECK (length(currency) BETWEEN 1 AND 8),
    provider       text NOT NULL CHECK (length(provider) BETWEEN 1 AND 40),
    created_at     timestamptz NOT NULL DEFAULT current_timestamp,
    CONSTRAINT payment_settlement_recipient CHECK (
        (kind IN ('partner_payable', 'partner_clawback') AND partner_id IS NOT NULL)
        OR (kind = 'platform_commission' AND partner_id IS NULL)
    )
);

-- At most one payable leg per intent: a succeeded transition (confirm or webhook) records it once.
CREATE UNIQUE INDEX payment_settlement_payable_uq ON payment_settlement (intent_id) WHERE kind = 'partner_payable';
CREATE INDEX payment_settlement_partner_idx ON payment_settlement (partner_id, created_at DESC) WHERE partner_id IS NOT NULL;
