package com.zangar.homeservices.payments.domain;

import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.UUID;

public record IntentRow(UUID id, UUID orderId, String consumer, String provider, String providerRef,
                             int amount, int commission, int refunded, String status, String currency, String idempotencyKey, Integer bps, UUID partner, String mode) {
    public static final String RAW_SELECT = """
            SELECT pi.id, pi.order_id, pi.consumer_subject, pi.provider, pi.provider_ref, pi.amount_tenge,
                   pi.commission_tenge, pi.refunded_tenge, pi.status, pi.currency, pi.idempotency_key, pi.commission_bps, pi.settlement_partner_id, pi.mode
            FROM payment_intent pi
            """;

    public static IntentRow raw(ResultSet rs, int n) throws SQLException {
        return new IntentRow(rs.getObject("id", UUID.class), rs.getObject("order_id", UUID.class), rs.getString("consumer_subject"),
                rs.getString("provider"), rs.getString("provider_ref"), rs.getInt("amount_tenge"), rs.getInt("commission_tenge"),
                rs.getInt("refunded_tenge"), rs.getString("status"), rs.getString("currency"), rs.getString("idempotency_key"),
                (Integer) rs.getObject("commission_bps"), rs.getObject("settlement_partner_id", UUID.class), rs.getString("mode"));
    }

    public PaymentProvider.IntentDraft draft() {
        return new PaymentProvider.IntentDraft(id, orderId, consumer, amount, commission);
    }
}
