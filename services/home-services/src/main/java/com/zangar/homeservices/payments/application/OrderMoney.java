package com.zangar.homeservices.payments.application;

import com.zangar.homeservices.payments.domain.PaymentErrors;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import static com.zangar.homeservices.payments.domain.PaymentErrors.notFound;

/** The server-side money facts of one order. Clients never supply an amount. */
record OrderMoney(UUID orderId, String orderNumber, String consumer, UUID partnerId, String partnerName, UUID specialistId,
                  String status, boolean confirmed, Integer amount, boolean paid) {

    /** {@code null} when the order can be paid now. */
    String blockedReason() {
        if (paid) return "already_paid";
        if (!"completed".equals(status) || !confirmed) return "completion_not_confirmed";
        return amount == null || amount <= 0 ? "no_amount" : null;
    }

    void requirePayable() {
        String reason = blockedReason();
        if (reason == null) return;
        throw PaymentErrors.invalidState(switch (reason) {
            case "already_paid" -> "Order already paid";
            case "no_amount" -> "Order has no payable amount";
            default -> "Completion must be confirmed before payment";
        });
    }

    /** Approved estimate total, else the fixed price snapshot. With {@code lock} the order row is held for the transaction. */
    static OrderMoney of(JdbcClient jdbc, UUID orderId, boolean lock) {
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
                               EXISTS (SELECT 1 FROM payment_intent pi WHERE pi.order_id = b.id
                                       AND pi.status IN ('succeeded','partially_refunded','refunded')) AS paid
                        FROM booking_request b JOIN partner p ON p.id = b.partner_id WHERE b.id = :id
                        """)
                .param("id", orderId)
                .query((rs, n) -> {
                    Number amount = (Number) rs.getObject("amount");
                    return new OrderMoney(rs.getObject("id", UUID.class), rs.getString("order_number"), rs.getString("consumer_subject"),
                            rs.getObject("partner_id", UUID.class), rs.getString("name"), rs.getObject("specialist_id", UUID.class),
                            rs.getString("status"), rs.getBoolean("confirmed"), amount == null ? null : amount.intValue(), rs.getBoolean("paid"));
                })
                .optional().orElseThrow(() -> notFound("booking_not_found", "Booking request not found"));
    }
}
