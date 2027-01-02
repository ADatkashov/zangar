-- Promo discounts now reduce what an order costs (marketing matrix 4.3a). Discounts are funded by the business partner;
-- ZANGAR money (funding 'platform' = ZANGAR, 'shared' = SHARED) stays behind marketing.platform_funding, which is off.

-- The discount a payment was opened with: amount_tenge is what the customer pays, amount + discount the order value.
ALTER TABLE payment_intent
    ADD COLUMN discount_tenge integer NOT NULL DEFAULT 0 CHECK (discount_tenge >= 0),
    ADD COLUMN promo_code     text CHECK (promo_code IS NULL OR length(promo_code) <= 32);

-- The cap as it was when the code was applied: a later edit of the code never changes the price of this order.
ALTER TABLE mkt_promo_redemption
    ADD COLUMN max_discount_tenge bigint CHECK (max_discount_tenge IS NULL OR max_discount_tenge > 0);

-- Reservations made while payments ignored discounts were never shown as a price: give them back.
INSERT INTO mkt_ledger_entry (promo_id, redemption_id, kind, funding, amount_tenge)
SELECT r.promo_id, r.id, 'release', leg.funding, leg.amount
FROM mkt_promo_redemption r
CROSS JOIN LATERAL (VALUES ('platform', r.platform_funded_tenge), ('partner', r.partner_funded_tenge)) AS leg(funding, amount)
WHERE r.status = 'reserved' AND leg.amount > 0;
UPDATE mkt_promo_code p SET reserved_tenge = p.reserved_tenge - x.total
FROM (SELECT promo_id, sum(discount_tenge) AS total FROM mkt_promo_redemption WHERE status = 'reserved' GROUP BY promo_id) x
WHERE p.id = x.promo_id;
UPDATE mkt_promo_redemption SET status = 'released', updated_at = current_timestamp WHERE status = 'reserved';

INSERT INTO mkt_feature_flag (flag_key, enabled) VALUES ('marketing.platform_funding', false) ON CONFLICT (flag_key) DO NOTHING;
-- Off until an operator turns it on; a choice an operator already made is kept.
UPDATE mkt_feature_flag SET enabled = false WHERE flag_key = 'marketing.promo_codes' AND updated_by = 'system';

-- The one place that says what discount an order has: the paid payment's once money has moved (it stays after a refund),
-- else the live redemption. No row means no discount.
CREATE FUNCTION order_promo_discount(booking uuid)
    RETURNS TABLE (discount_tenge integer, promo_code text) LANGUAGE sql STABLE AS $$
    (SELECT pi.discount_tenge, pi.promo_code FROM payment_intent pi
      WHERE pi.order_id = booking AND pi.status IN ('succeeded', 'partially_refunded', 'refunded')
      ORDER BY pi.created_at DESC LIMIT 1)
    UNION ALL
    (SELECT r.discount_tenge::integer, p.code FROM mkt_promo_redemption r JOIN mkt_promo_code p ON p.id = r.promo_id
      WHERE r.order_id = booking AND r.status IN ('reserved', 'redeemed')
        AND NOT EXISTS (SELECT 1 FROM payment_intent pi WHERE pi.order_id = booking
                        AND pi.status IN ('succeeded', 'partially_refunded', 'refunded')))
$$;
