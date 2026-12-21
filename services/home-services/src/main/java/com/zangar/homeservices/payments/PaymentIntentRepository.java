package com.zangar.homeservices.payments;

import static com.zangar.homeservices.payments.PaymentErrors.notFound;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

@Repository
class PaymentIntentRepository {
    private static final String VIEW_SELECT = """
            SELECT pi.id, pi.order_id, b.order_number, pi.status, pi.amount_tenge, 0 AS commission_tenge,
                   pi.refunded_tenge, pi.provider, pi.currency, pi.created_at
            FROM payment_intent pi JOIN booking_request b ON b.id = pi.order_id
            """;

    private final JdbcClient jdbc;

    PaymentIntentRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    private static IntentView view(ResultSet rs, int n) throws SQLException {
        OffsetDateTime created = rs.getObject("created_at", OffsetDateTime.class);
        return new IntentView(rs.getObject("id", UUID.class), rs.getObject("order_id", UUID.class), rs.getString("order_number"),
                rs.getString("status"), rs.getInt("amount_tenge"), rs.getInt("commission_tenge"), rs.getInt("refunded_tenge"),
                rs.getString("provider"), rs.getString("currency"), created == null ? null : created.toString());
    }

    void event(UUID intentId, String type, String payload) {
        event(intentId, type, payload, null);
    }

    void event(UUID intentId, String type, String payload, String providerEventId) {
        jdbc.sql("INSERT INTO payment_event(id, intent_id, type, payload, provider_event_id) VALUES (:id, :intent, :type, CAST(:payload AS jsonb), :eventId)")
                .param("id", UUID.randomUUID()).param("intent", intentId).param("type", type).param("payload", payload)
                .param("eventId", providerEventId).update();
    }

    private Optional<IntentView> viewWhere(String where, String param, Object value) {
        return jdbc.sql(VIEW_SELECT + where).param(param, value).query(PaymentIntentRepository::view).optional();
    }

    IntentView viewById(UUID id) {
        return viewWhere("WHERE pi.id = :v", "v", id)
                .orElseThrow(() -> notFound("payment_not_found", "Payment not found"));
    }

    Optional<IntentRow> ownedIntent(String consumer, UUID id) {
        return jdbc.sql(IntentRow.RAW_SELECT + "WHERE pi.id = :id AND pi.consumer_subject = :c FOR UPDATE")
                .param("id", id).param("c", consumer).query(IntentRow::raw).optional();
    }

    Optional<IntentView> replay(String consumer, String key) {
        return jdbc.sql(VIEW_SELECT + "WHERE pi.consumer_subject = :c AND pi.idempotency_key = :k")
                .param("c", consumer).param("k", key).query(PaymentIntentRepository::view).optional();
    }

    Optional<IntentView> active(UUID orderId) {
        return viewWhere("WHERE pi.order_id = :v AND pi.status IN ('created', 'processing')", "v", orderId);
    }

    boolean alreadyPaid(UUID orderId) {
        return viewWhere("WHERE pi.order_id = :v AND pi.status IN ('succeeded','partially_refunded','refunded') LIMIT 1",
                "v", orderId).isPresent();
    }

    List<IntentView> mine(String consumer) {
        return jdbc.sql(VIEW_SELECT + "WHERE pi.consumer_subject = :c ORDER BY pi.created_at DESC LIMIT 100")
                .param("c", consumer).query(PaymentIntentRepository::view).list();
    }

    IntentView orderPayment(String consumer, UUID orderId) {
        boolean owned = jdbc.sql("SELECT 1 FROM booking_request WHERE id = :id AND consumer_subject = :c")
                .param("id", orderId).param("c", consumer).query(Integer.class).optional().isPresent();
        if (!owned) throw notFound("booking_not_found", "Booking request not found");
        return viewWhere("WHERE pi.order_id = :v ORDER BY pi.created_at DESC LIMIT 1", "v", orderId)
                .orElseThrow(() -> notFound("payment_not_found", "No payment for this order yet"));
    }
}
