package com.zangar.homeservices.payments.infrastructure;

import com.zangar.homeservices.payments.domain.OrderMoney;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;
import static com.zangar.homeservices.payments.domain.PaymentErrors.notFound;

@Repository
public class OrderMoneyRepository {
    private final JdbcClient jdbc;

    public OrderMoneyRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    /** Locks the order of this consumer; another consumer's order answers 404. */
    public void lockOwned(UUID orderId, String consumer) {
        jdbc.sql("SELECT id FROM booking_request WHERE id = :id AND consumer_subject = :c FOR UPDATE")
                .param("id", orderId).param("c", consumer).query(UUID.class).optional()
                .orElseThrow(() -> notFound("booking_not_found", "Booking request not found"));
    }

    /**
     * Holds the order against other claims, confirmations and rejections, but not against the key share that a history
     * event takes: a return writes its event while it already holds the payment.
     */
    public void lockForClaim(UUID orderId) {
        jdbc.sql("SELECT id FROM booking_request WHERE id = :id FOR NO KEY UPDATE")
                .param("id", orderId).query(UUID.class).optional()
                .orElseThrow(() -> notFound("booking_not_found", "Booking request not found"));
    }

    /** Approved estimate total, else the fixed price snapshot, less the order's promo discount. With {@code lock} the order row is held for the transaction. */
    public OrderMoney of(UUID orderId, boolean lock) {
        if (lock) {
            jdbc.sql("SELECT id FROM booking_request WHERE id = :id FOR UPDATE").param("id", orderId).query(UUID.class).optional()
                    .orElseThrow(() -> notFound("booking_not_found", "Booking request not found"));
        }
        return jdbc.sql("""
                        SELECT b.id, b.order_number, b.consumer_subject, b.partner_id, p.name, b.specialist_id, b.status,
                               EXISTS (SELECT 1 FROM completion_confirmation cc WHERE cc.booking_id = b.id) AS confirmed,
                               CASE WHEN EXISTS (SELECT 1 FROM estimate e WHERE e.booking_id = b.id AND e.status = 'approved')
                                    THEN (SELECT sum(e.amount_tenge) FROM estimate e WHERE e.booking_id = b.id AND e.status = 'approved')
                                    WHEN b.price_type = 'fixed' THEN b.price_from END AS amount,
                               d.discount_tenge, d.promo_code,
                               EXISTS (SELECT 1 FROM mkt_feature_flag f WHERE f.flag_key = 'marketing.promo_codes' AND f.enabled) AS promo_codes,
                               EXISTS (SELECT 1 FROM payment_intent pi WHERE pi.order_id = b.id
                                       AND pi.status IN ('succeeded','partially_refunded','refunded')) AS paid
                        FROM booking_request b JOIN partner p ON p.id = b.partner_id
                        LEFT JOIN LATERAL order_promo_discount(b.id) d ON true WHERE b.id = :id
                        """)
                .param("id", orderId)
                .query((rs, n) -> {
                    Number amount = (Number) rs.getObject("amount");
                    // A discount never makes an order free: at least one tenge stays payable.
                    int discount = amount == null ? 0 : Math.max(0, Math.min(rs.getInt("discount_tenge"), amount.intValue() - 1));
                    return new OrderMoney(rs.getObject("id", UUID.class), rs.getString("order_number"), rs.getString("consumer_subject"),
                            rs.getObject("partner_id", UUID.class), rs.getString("name"), rs.getObject("specialist_id", UUID.class),
                            rs.getString("status"), rs.getBoolean("confirmed"), amount == null ? null : amount.intValue() - discount, rs.getBoolean("paid"),
                            discount, discount == 0 ? null : rs.getString("promo_code"), rs.getBoolean("promo_codes"));
                })
                .optional().orElseThrow(() -> notFound("booking_not_found", "Booking request not found"));
    }
}
