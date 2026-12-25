package com.zangar.homeservices.payments.application;

import com.zangar.homeservices.payments.domain.PaymentModes;
import com.zangar.homeservices.payments.infrastructure.PaymentIntentRepository;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.List;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import static com.zangar.homeservices.payments.domain.PaymentErrors.invalidState;
import static com.zangar.homeservices.payments.domain.PaymentErrors.notFound;

/**
 * Money returned outside ZANGAR: requested (Control) -> sent (business) -> confirmed (client, or a Control
 * operator with a reason). Only a confirmed return counts as refunded. Every transition is written to the
 * append-only payment history.
 */
@Service
public class DirectReturns {
    public record ReturnView(UUID id, UUID intentId, UUID orderId, String orderNumber, int amountTenge, String reason, String state,
                             String method, String requestedByRole, String createdAt, String sentAt, String closedAt,
                             String closedByRole, String closeNote, UUID disputeId) {}

    private record Intent(UUID id, UUID orderId, String mode, String status, int amount, int refunded) {}

    private static final String SELECT = """
            SELECT r.id, r.intent_id, pi.order_id, b.order_number, r.amount_tenge, r.reason, r.state, r.method, r.requested_by_role,
                   r.created_at, r.sent_at, r.closed_at, r.closed_by_role, r.close_note, r.dispute_id
            FROM payment_return r JOIN payment_intent pi ON pi.id = r.intent_id JOIN booking_request b ON b.id = pi.order_id
            """;

    private final JdbcClient jdbc;
    private final DirectPayments direct;

    DirectReturns(JdbcClient jdbc, DirectPayments direct) {
        this.jdbc = jdbc;
        this.direct = direct;
    }

    private static ReturnView view(ResultSet rs, int n) throws SQLException {
        return new ReturnView(rs.getObject("id", UUID.class), rs.getObject("intent_id", UUID.class), rs.getObject("order_id", UUID.class),
                rs.getString("order_number"), rs.getInt("amount_tenge"), rs.getString("reason"), rs.getString("state"),
                rs.getString("method"), rs.getString("requested_by_role"), PaymentIntentRepository.iso(rs, "created_at"),
                PaymentIntentRepository.iso(rs, "sent_at"), PaymentIntentRepository.iso(rs, "closed_at"),
                rs.getString("closed_by_role"), rs.getString("close_note"), rs.getObject("dispute_id", UUID.class));
    }

    public List<ReturnView> of(UUID intentId) {
        return jdbc.sql(SELECT + "WHERE r.intent_id = :i ORDER BY r.created_at, r.id").param("i", intentId).query(DirectReturns::view).list();
    }

    public List<ReturnView> ofOrder(UUID orderId) {
        return jdbc.sql(SELECT + "WHERE pi.order_id = :o ORDER BY r.created_at, r.id").param("o", orderId).query(DirectReturns::view).list();
    }

    public record Page(long total, List<ReturnView> items) {}

    public Page page(String state, int limit, int offset) {
        String where = "WHERE (CAST(:s AS text) IS NULL OR r.state = :s) ";
        var items = jdbc.sql(SELECT + where + "ORDER BY r.created_at DESC, r.id LIMIT :limit OFFSET :offset")
                .param("s", state).param("limit", limit).param("offset", offset).query(DirectReturns::view).list();
        long total = jdbc.sql("SELECT count(*) FROM payment_return r " + where).param("s", state).query(Long.class).single();
        return new Page(total, items);
    }

    public ReturnView get(UUID returnId) {
        return jdbc.sql(SELECT + "WHERE r.id = :id").param("id", returnId).query(DirectReturns::view).optional()
                .orElseThrow(() -> notFound("payment_return_not_found", "Return not found"));
    }

    private Intent lock(UUID intentId) {
        return jdbc.sql("SELECT id, order_id, mode, status, amount_tenge, refunded_tenge FROM payment_intent WHERE id = :i FOR UPDATE")
                .param("i", intentId)
                .query((rs, n) -> new Intent(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class), rs.getString(3), rs.getString(4),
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

    /**
     * Control asks ({@code role = control}, state requested) or the business records (state sent) a return.
     * {@code amountTenge == null} means everything still returnable. A repeated key returns the first record.
     */
    @Transactional
    public ReturnView create(UUID intentId, Integer amountTenge, String reason, String method, String role, String actor, UUID key, UUID disputeId) {
        Intent in = lock(intentId);
        if (key != null) {
            var prior = jdbc.sql("SELECT id, amount_tenge FROM payment_return WHERE intent_id = :i AND request_key = :k")
                    .param("i", intentId).param("k", key).query((rs, n) -> new Object[] {rs.getObject(1, UUID.class), rs.getInt(2)}).optional();
            if (prior.isPresent()) {
                if (amountTenge != null && amountTenge != (int) prior.get()[1]) throw invalidState("Return key reused with a different amount");
                return get((UUID) prior.get()[0]);
            }
        }
        if (!PaymentModes.DIRECT.equals(in.mode()) || !List.of("succeeded", "partially_refunded").contains(in.status())) {
            throw invalidState("Only a confirmed direct payment can be returned");
        }
        int returnable = returnable(intentId);
        int amount = amountTenge == null ? returnable : amountTenge;
        if (amount < 1 || amount > returnable) throw invalidState("Return exceeds the amount still returnable");
        UUID id = UUID.randomUUID();
        boolean sent = "business".equals(role);
        jdbc.sql("""
                        INSERT INTO payment_return(id, intent_id, amount_tenge, reason, state, method, requested_by_role, requested_by,
                                                   request_key, dispute_id, sent_at)
                        VALUES (:id, :i, :a, :why, :state, :m, :role, :actor, :k, :d, CASE WHEN :sent THEN clock_timestamp() END)
                        """)
                .param("id", id).param("i", intentId).param("a", amount).param("why", reason).param("state", sent ? "sent" : "requested")
                .param("m", method).param("role", role).param("actor", actor).param("k", key).param("d", disputeId).param("sent", sent).update();
        String event = sent ? "payment.return_sent" : "payment.return_requested";
        direct.record(intentId, event, role, actor, amount, method, reason);
        direct.bookingEvent(in.orderId(), role, actor, sent ? "payment_return_sent" : "payment_return_requested");
        return get(id);
    }

    /** The business states it has returned the money for a request (or again after the client said it did not arrive). */
    @Transactional
    public ReturnView send(UUID returnId, String method, String actor) {
        ReturnView current = get(returnId);
        Intent in = lock(current.intentId());
        current = get(returnId);
        if ("sent".equals(current.state())) return current;
        if (!List.of("requested", "rejected").contains(current.state())) throw invalidState("This return is closed");
        jdbc.sql("UPDATE payment_return SET state = 'sent', method = :m, sent_at = clock_timestamp(), close_note = NULL WHERE id = :id")
                .param("m", method).param("id", returnId).update();
        direct.record(in.id(), "payment.return_sent", "business", actor, current.amountTenge(), method, null);
        direct.bookingEvent(in.orderId(), "business", actor, "payment_return_sent");
        return get(returnId);
    }

    /** Confirmation of receipt by the client, or by a Control operator closing the case with a reason. */
    @Transactional
    public ReturnView confirm(UUID returnId, String role, String actor, String note) {
        ReturnView current = get(returnId);
        Intent in = lock(current.intentId());
        current = get(returnId);
        if ("confirmed".equals(current.state())) return current;
        if (!List.of("sent", "rejected").contains(current.state())) throw invalidState("The business has not reported this return yet");
        close(returnId, "confirmed", role, actor, note);
        int refunded = in.refunded() + current.amountTenge();
        jdbc.sql("UPDATE payment_intent SET refunded_tenge = :r, status = :st, updated_at = current_timestamp WHERE id = :id")
                .param("r", refunded).param("st", refunded == in.amount() ? "refunded" : "partially_refunded").param("id", in.id()).update();
        direct.record(in.id(), "payment.return_confirmed", role, actor, current.amountTenge(), null, note);
        return get(returnId);
    }

    @Transactional
    public ReturnView reject(UUID returnId, String consumer, String reason) {
        ReturnView current = get(returnId);
        Intent in = lock(current.intentId());
        current = get(returnId);
        if ("rejected".equals(current.state())) return current;
        if (!"sent".equals(current.state())) throw invalidState("There is no reported return to reject");
        jdbc.sql("UPDATE payment_return SET state = 'rejected', close_note = :n WHERE id = :id").param("n", reason).param("id", returnId).update();
        direct.record(in.id(), "payment.return_rejected", "consumer", consumer, current.amountTenge(), null, reason);
        direct.bookingEvent(in.orderId(), "consumer", consumer, "payment_return_rejected");
        return get(returnId);
    }

    /** Control withdraws a request the business has not (successfully) fulfilled. */
    @Transactional
    public ReturnView cancel(UUID returnId, String actor, String note) {
        ReturnView current = get(returnId);
        Intent in = lock(current.intentId());
        current = get(returnId);
        if ("cancelled".equals(current.state())) return current;
        if (!List.of("requested", "rejected").contains(current.state())) throw invalidState("This return cannot be cancelled");
        close(returnId, "cancelled", "control", actor, note);
        direct.record(in.id(), "payment.return_cancelled", "control", actor, current.amountTenge(), null, note);
        return get(returnId);
    }

    private void close(UUID returnId, String state, String role, String actor, String note) {
        jdbc.sql("""
                        UPDATE payment_return SET state = :s, closed_at = clock_timestamp(), closed_by = :a, closed_by_role = :r,
                               close_note = :n WHERE id = :id
                        """).param("s", state).param("a", actor).param("r", role).param("n", note).param("id", returnId).update();
    }
}
