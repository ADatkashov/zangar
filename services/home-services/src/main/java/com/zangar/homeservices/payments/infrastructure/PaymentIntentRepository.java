package com.zangar.homeservices.payments.infrastructure;

import com.zangar.homeservices.payments.application.IntentView;
import com.zangar.homeservices.payments.domain.IntentRow;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;
import static com.zangar.homeservices.payments.domain.PaymentErrors.notFound;

@Repository
public class PaymentIntentRepository {
    public static final String VIEW_COLUMNS = """
            pi.id, pi.order_id, b.order_number, pi.status, pi.amount_tenge, 0 AS commission_tenge,
            pi.refunded_tenge, pi.provider, pi.currency, pi.created_at, pi.mode, pi.method, pi.instructions,
            pi.claimed_at, pi.confirmed_at, pi.confirmed_by_role, pi.rejected_at, pi.rejection_reason, p.name AS partner_name,
            (SELECT count(*) FROM payment_return r WHERE r.intent_id = pi.id AND r.state IN ('requested','sent','rejected')) AS open_returns
            """;
    public static final String VIEW_FROM = " " + """
            FROM payment_intent pi JOIN booking_request b ON b.id = pi.order_id JOIN partner p ON p.id = b.partner_id
            """;
    private static final String VIEW_SELECT = "SELECT " + VIEW_COLUMNS + VIEW_FROM;

    private final JdbcClient jdbc;

    public PaymentIntentRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public static IntentView view(ResultSet rs, int n) throws SQLException {
        return new IntentView(rs.getObject("id", UUID.class), rs.getObject("order_id", UUID.class), rs.getString("order_number"),
                rs.getString("status"), rs.getInt("amount_tenge"), rs.getInt("commission_tenge"), rs.getInt("refunded_tenge"),
                rs.getString("provider"), rs.getString("currency"), iso(rs, "created_at"), rs.getString("mode"), rs.getString("method"),
                rs.getString("instructions"), iso(rs, "claimed_at"), iso(rs, "confirmed_at"), rs.getString("confirmed_by_role"),
                iso(rs, "rejected_at"), rs.getString("rejection_reason"), rs.getString("partner_name"), rs.getInt("open_returns"));
    }

    public static String iso(ResultSet rs, String column) throws SQLException {
        OffsetDateTime t = rs.getObject(column, OffsetDateTime.class);
        return t == null ? null : t.toString();
    }

    public void event(UUID intentId, String type, String payload) {
        event(intentId, type, payload, null);
    }

    /** {@code clock_timestamp} keeps several events of one transaction in the order they happened. */
    public void event(UUID intentId, String type, String payload, String providerEventId) {
        jdbc.sql("INSERT INTO payment_event(id, intent_id, type, payload, provider_event_id, created_at)"
                        + " VALUES (:id, :intent, :type, CAST(:payload AS jsonb), :eventId, clock_timestamp())")
                .param("id", UUID.randomUUID()).param("intent", intentId).param("type", type).param("payload", payload)
                .param("eventId", providerEventId).update();
    }

    private Optional<IntentView> viewWhere(String where, String param, Object value) {
        return jdbc.sql(VIEW_SELECT + where).param(param, value).query(PaymentIntentRepository::view).optional();
    }

    public IntentView viewById(UUID id) {
        return viewWhere("WHERE pi.id = :v", "v", id)
                .orElseThrow(() -> notFound("payment_not_found", "Payment not found"));
    }

    public Optional<IntentRow> ownedIntent(String consumer, UUID id) {
        return jdbc.sql(IntentRow.RAW_SELECT + "WHERE pi.id = :id AND pi.consumer_subject = :c FOR UPDATE")
                .param("id", id).param("c", consumer).query(IntentRow::raw).optional();
    }

    public Optional<IntentView> replay(String consumer, String key) {
        return jdbc.sql(VIEW_SELECT + "WHERE pi.consumer_subject = :c AND pi.idempotency_key = :k")
                .param("c", consumer).param("k", key).query(PaymentIntentRepository::view).optional();
    }

    public Optional<IntentView> active(UUID orderId) {
        return viewWhere("WHERE pi.order_id = :v AND pi.status IN ('created', 'processing')", "v", orderId);
    }

    boolean alreadyPaid(UUID orderId) {
        return viewWhere("WHERE pi.order_id = :v AND pi.status IN ('succeeded','partially_refunded','refunded') LIMIT 1",
                "v", orderId).isPresent();
    }

    public List<IntentView> mine(String consumer) {
        return jdbc.sql(VIEW_SELECT + "WHERE pi.consumer_subject = :c ORDER BY pi.created_at DESC LIMIT 100")
                .param("c", consumer).query(PaymentIntentRepository::view).list();
    }

    public IntentView orderPayment(String consumer, UUID orderId) {
        boolean owned = jdbc.sql("SELECT 1 FROM booking_request WHERE id = :id AND consumer_subject = :c")
                .param("id", orderId).param("c", consumer).query(Integer.class).optional().isPresent();
        if (!owned) throw notFound("booking_not_found", "Booking request not found");
        return viewWhere("WHERE pi.order_id = :v ORDER BY pi.created_at DESC LIMIT 1", "v", orderId)
                .orElseThrow(() -> notFound("payment_not_found", "No payment for this order yet"));
    }
}
