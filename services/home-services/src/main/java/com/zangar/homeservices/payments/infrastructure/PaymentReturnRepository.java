package com.zangar.homeservices.payments.infrastructure;

import com.zangar.homeservices.payments.application.DirectPaymentViews.ControlReturn;
import com.zangar.homeservices.payments.application.DirectPaymentViews.ReturnView;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;
import static com.zangar.homeservices.payments.domain.PaymentErrors.notFound;
import static com.zangar.homeservices.payments.infrastructure.SqlTimes.iso;

/** The {@code payment_return} rows of direct payments, and the intent lock that serialises their changes. */
@Repository
public class PaymentReturnRepository {
    private static final String SELECT = """
            SELECT r.id, r.intent_id, pi.order_id, b.order_number, r.amount_tenge, r.reason, r.state, r.method, r.requested_by_role,
                   r.created_at, r.sent_at, r.closed_at, r.closed_by_role, r.close_note, r.dispute_id
            FROM payment_return r JOIN payment_intent pi ON pi.id = r.intent_id JOIN booking_request b ON b.id = pi.order_id
            """;
    private static final String BY_STATE = "WHERE (CAST(:s AS text) IS NULL OR r.state = :s) ";

    public record LockedIntent(UUID id, UUID orderId, String mode, String status, int amount, int refunded) {}

    public record Prior(UUID id, int amountTenge) {}

    private final JdbcClient jdbc;

    public PaymentReturnRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    private static ReturnView view(ResultSet rs, int n) throws SQLException {
        return new ReturnView(rs.getObject("id", UUID.class), rs.getObject("intent_id", UUID.class), rs.getObject("order_id", UUID.class),
                rs.getString("order_number"), rs.getInt("amount_tenge"), rs.getString("reason"), rs.getString("state"),
                rs.getString("method"), rs.getString("requested_by_role"), iso(rs, "created_at"),
                iso(rs, "sent_at"), iso(rs, "closed_at"),
                rs.getString("closed_by_role"), rs.getString("close_note"), rs.getObject("dispute_id", UUID.class));
    }

    public List<ReturnView> ofIntent(UUID intentId) {
        return jdbc.sql(SELECT + "WHERE r.intent_id = :i ORDER BY r.created_at, r.id").param("i", intentId).query(PaymentReturnRepository::view).list();
    }

    public List<ReturnView> ofOrder(UUID orderId) {
        return jdbc.sql(SELECT + "WHERE pi.order_id = :o ORDER BY r.created_at, r.id").param("o", orderId).query(PaymentReturnRepository::view).list();
    }

    private static final String CREATED = "AND (CAST(:from AS timestamptz) IS NULL OR r.created_at >= :from) "
            + "AND (CAST(:to AS timestamptz) IS NULL OR r.created_at < :to) ";

    public List<ControlReturn> page(String state, OffsetDateTime from, OffsetDateTime to, int limit, int offset) {
        return jdbc.sql("""
                SELECT r.id, r.intent_id, pi.order_id, b.order_number, r.amount_tenge, r.reason, r.state, r.method, r.requested_by_role,
                       r.created_at, r.sent_at, r.closed_at, r.closed_by_role, r.close_note, r.dispute_id,
                       p.name AS partner_name, o.title AS service_title, op.display_name AS requested_by_name
                FROM payment_return r JOIN payment_intent pi ON pi.id = r.intent_id JOIN booking_request b ON b.id = pi.order_id
                JOIN service_offer o ON o.id = b.offer_id
                JOIN partner p ON p.id = o.partner_id
                LEFT JOIN control_operator op ON r.requested_by_role = 'control' AND op.subject = r.requested_by
                """ + BY_STATE + CREATED + "ORDER BY r.created_at DESC, r.id LIMIT :limit OFFSET :offset")
                .param("s", state).param("from", from).param("to", to).param("limit", limit).param("offset", offset)
                .query((rs, n) -> {
                    ReturnView r = view(rs, n);
                    return new ControlReturn(r.id(), r.intentId(), r.orderId(), r.orderNumber(), r.amountTenge(), r.reason(), r.state(),
                            r.method(), r.requestedByRole(), r.createdAt(), r.sentAt(), r.closedAt(), r.closedByRole(), r.closeNote(),
                            r.disputeId(), rs.getString("partner_name"), rs.getString("service_title"), rs.getString("requested_by_name"));
                }).list();
    }

    public record Totals(long count, long amountTenge) {}

    public Totals totals(String state, OffsetDateTime from, OffsetDateTime to) {
        return jdbc.sql("SELECT count(*), coalesce(sum(r.amount_tenge), 0) FROM payment_return r " + BY_STATE + CREATED)
                .param("s", state).param("from", from).param("to", to)
                .query((rs, n) -> new Totals(rs.getLong(1), rs.getLong(2))).single();
    }

    public Optional<ReturnView> find(UUID returnId) {
        return jdbc.sql(SELECT + "WHERE r.id = :id").param("id", returnId).query(PaymentReturnRepository::view).optional();
    }

    public LockedIntent lockIntent(UUID intentId) {
        return jdbc.sql("SELECT id, order_id, mode, status, amount_tenge, refunded_tenge FROM payment_intent WHERE id = :i FOR UPDATE")
                .param("i", intentId)
                .query((rs, n) -> new LockedIntent(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class), rs.getString(3), rs.getString(4),
                        rs.getInt(5), rs.getInt(6)))
                .optional().orElseThrow(() -> notFound("payment_not_found", "Payment not found"));
    }

    /** What can still be asked back: the payment minus confirmed and open returns. */
    public int returnable(UUID intentId) {
        return jdbc.sql("""
                        SELECT CASE WHEN pi.mode = 'direct' AND pi.status IN ('succeeded','partially_refunded') THEN
                               pi.amount_tenge - pi.refunded_tenge - coalesce((SELECT sum(r.amount_tenge) FROM payment_return r
                                   WHERE r.intent_id = pi.id AND r.state IN ('requested','sent','rejected')), 0) ELSE 0 END
                        FROM payment_intent pi WHERE pi.id = :i
                        """).param("i", intentId).query(Integer.class).optional().orElse(0);
    }

    public Optional<Prior> byRequestKey(UUID intentId, UUID key) {
        return jdbc.sql("SELECT id, amount_tenge FROM payment_return WHERE intent_id = :i AND request_key = :k")
                .param("i", intentId).param("k", key).query((rs, n) -> new Prior(rs.getObject(1, UUID.class), rs.getInt(2))).optional();
    }

    public void insert(UUID id, UUID intentId, int amount, String reason, String method, String role, String actor, UUID key,
                       UUID disputeId, boolean sent) {
        jdbc.sql("""
                        INSERT INTO payment_return(id, intent_id, amount_tenge, reason, state, method, requested_by_role, requested_by,
                                                   request_key, dispute_id, sent_at)
                        VALUES (:id, :i, :a, :why, :state, :m, :role, :actor, :k, :d, CASE WHEN :sent THEN clock_timestamp() END)
                        """)
                .param("id", id).param("i", intentId).param("a", amount).param("why", reason).param("state", sent ? "sent" : "requested")
                .param("m", method).param("role", role).param("actor", actor).param("k", key).param("d", disputeId).param("sent", sent).update();
    }

    public void markSent(UUID returnId, String method) {
        jdbc.sql("UPDATE payment_return SET state = 'sent', method = :m, sent_at = clock_timestamp(), close_note = NULL WHERE id = :id")
                .param("m", method).param("id", returnId).update();
    }

    public void markRejected(UUID returnId, String reason) {
        jdbc.sql("UPDATE payment_return SET state = 'rejected', close_note = :n WHERE id = :id").param("n", reason).param("id", returnId).update();
    }

    public void close(UUID returnId, String state, String role, String actor, String note) {
        jdbc.sql("""
                        UPDATE payment_return SET state = :s, closed_at = clock_timestamp(), closed_by = :a, closed_by_role = :r,
                               close_note = :n WHERE id = :id
                        """).param("s", state).param("a", actor).param("r", role).param("n", note).param("id", returnId).update();
    }
}
