-- Unset rate denotes historical surcharge accounting. Old writers also default to model 1.
ALTER TABLE payment_intent
    ADD COLUMN pricing_model smallint NOT NULL DEFAULT 1,
    ADD COLUMN commission_bps integer,
    ADD COLUMN settlement_partner_id uuid,
    ADD CONSTRAINT payment_pricing_snapshot CHECK (
        (pricing_model = 1 AND commission_bps IS NULL AND settlement_partner_id IS NULL)
        OR (pricing_model = 2 AND commission_bps IS NOT NULL AND commission_bps BETWEEN 0 AND 10000
            AND settlement_partner_id IS NOT NULL
            AND commission_tenge = (amount_tenge::bigint * commission_bps + 5000) / 10000)
    );

ALTER TABLE payment_settlement
    DROP CONSTRAINT payment_settlement_kind_check,
    DROP CONSTRAINT payment_settlement_recipient,
    DROP CONSTRAINT payment_settlement_amount_tenge_check,
    ADD CONSTRAINT settlement_amount CHECK (amount_tenge > 0 OR (amount_tenge = 0 AND kind = 'partner_payable')),
    ADD CONSTRAINT settlement_recipient CHECK (
        (kind IN ('partner_payable','partner_clawback') AND partner_id IS NOT NULL)
        OR (kind IN ('platform_commission','commission_reversal') AND partner_id IS NULL)
    );

ALTER TABLE payment_event ADD COLUMN refund_key uuid;
CREATE UNIQUE INDEX payment_event_refund_key ON payment_event(intent_id, refund_key)
    WHERE refund_key IS NOT NULL;
