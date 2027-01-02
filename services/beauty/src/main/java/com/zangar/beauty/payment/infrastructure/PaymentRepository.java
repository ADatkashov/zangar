package com.zangar.beauty.payment.infrastructure;

import com.zangar.beauty.payment.domain.PaymentContext;
import com.zangar.beauty.payment.domain.PaymentRules;
import com.zangar.beauty.payment.domain.PaymentView;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Direct payment records. Writers lock the appointment row first, so actions on one visit never interleave. */
@Repository
public class PaymentRepository {
    /** The amount due is the price of the visit less a promo discount applied to it. */
    private static final String CONTEXT = "SELECT id, consumer_subject, status, price_type, price_from_tenge, "
            + "final_price_tenge, final_price_status, agreed_price_tenge, "
            + "coalesce(agreed_price_tenge, price_from_tenge) - coalesce(("
            + "SELECT r.discount_tenge FROM beauty_promo_redemption r WHERE r.appointment_id = appointment_request.id "
            + "AND r.status IN ('reserved', 'redeemed')), 0) AS due_tenge FROM appointment_request WHERE id = :id ";

    private final JdbcClient jdbc;

    PaymentRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public Optional<PaymentContext> forConsumer(String consumer, UUID appointmentId, boolean lock) {
        return context("AND consumer_subject = :owner", consumer, appointmentId, lock);
    }

    public Optional<PaymentContext> forPartner(UUID partnerId, UUID appointmentId, boolean lock) {
        return context("AND partner_id = :owner", partnerId, appointmentId, lock);
    }

    private Optional<PaymentContext> context(String audience, Object owner, UUID appointmentId, boolean lock) {
        if (lock) {
            // A separate statement: the discount read below must see what was committed while waiting for the lock.
            jdbc.sql("SELECT 1 FROM appointment_request WHERE id = :id " + audience + " FOR NO KEY UPDATE")
                    .param("id", appointmentId).param("owner", owner).query((rs, i) -> 0).list();
        }
        return jdbc.sql(CONTEXT + audience)
                .param("id", appointmentId)
                .param("owner", owner)
                .query((rs, i) -> new PaymentContext(rs.getObject("id", UUID.class), rs.getString("consumer_subject"),
                        rs.getString("status"), rs.getInt("due_tenge"), rs.getString("price_type"), rs.getInt("price_from_tenge"),
                        rs.getObject("final_price_tenge", Integer.class), rs.getString("final_price_status"),
                        rs.getObject("agreed_price_tenge", Integer.class)))
                .optional();
    }

    public void setFinalPrice(UUID appointmentId, int amountTenge, String status) {
        jdbc.sql("UPDATE appointment_request SET final_price_tenge = :amount, final_price_status = :status, "
                        + "agreed_price_tenge = CASE WHEN :status = 'accepted' THEN :amount ELSE agreed_price_tenge END, "
                        + "version = version + 1, updated_at = current_timestamp WHERE id = :id")
                .param("amount", amountTenge).param("status", status).param("id", appointmentId).update();
    }

    public PaymentView view(PaymentContext context) {
        List<PaymentView.Entry> history = history(context.appointmentId());
        return jdbc.sql("""
                        SELECT status, method, amount_tenge, commission_tenge, currency, claimed_at, confirmed_at,
                               rejected_at, rejection_reason
                        FROM appointment_payment WHERE appointment_id = :id
                        """)
                .param("id", context.appointmentId())
                .query((rs, i) -> new PaymentView(context.appointmentId(), rs.getString("status"), rs.getString("method"),
                        rs.getInt("amount_tenge"), rs.getInt("commission_tenge"), rs.getString("currency").trim(),
                        context.priceType(), context.finalPriceTenge(), context.finalPriceStatus(), context.agreedPriceTenge(),
                        rs.getObject("claimed_at", OffsetDateTime.class),
                        rs.getObject("confirmed_at", OffsetDateTime.class), rs.getObject("rejected_at", OffsetDateTime.class),
                        rs.getString("rejection_reason"), history))
                .optional()
                .orElseGet(() -> new PaymentView(context.appointmentId(), PaymentRules.NOT_SELECTED, null,
                        context.amountTenge(), 0, "KZT", context.priceType(), context.finalPriceTenge(),
                        context.finalPriceStatus(),
                        context.agreedPriceTenge(), null, null, null, null, history));
    }

    private List<PaymentView.Entry> history(UUID appointmentId) {
        return jdbc.sql("""
                        SELECT action, actor_role, method, amount_tenge, reason, created_at
                        FROM appointment_payment_event WHERE appointment_id = :id ORDER BY id
                        """)
                .param("id", appointmentId)
                .query((rs, i) -> new PaymentView.Entry(rs.getString("action"), rs.getString("actor_role"),
                        rs.getString("method"), rs.getInt("amount_tenge"), rs.getString("reason"),
                        rs.getObject("created_at", OffsetDateTime.class)))
                .list();
    }

    public void insert(UUID appointmentId, String method, int amountTenge) {
        jdbc.sql("INSERT INTO appointment_payment (appointment_id, method, status, amount_tenge) "
                        + "VALUES (:id, :method, 'created', :amount)")
                .param("id", appointmentId).param("method", method).param("amount", amountTenge).update();
    }

    public void changeMethod(UUID appointmentId, String method) {
        update("method = :value", appointmentId, method);
    }

    public void claim(UUID appointmentId) {
        jdbc.sql("UPDATE appointment_payment SET status = 'processing', claimed_at = current_timestamp, "
                        + "rejected_at = NULL, rejection_reason = NULL, version = version + 1, updated_at = current_timestamp "
                        + "WHERE appointment_id = :id")
                .param("id", appointmentId).update();
    }

    public void confirm(UUID appointmentId, String method, String subject) {
        jdbc.sql("UPDATE appointment_payment SET status = 'succeeded', method = :method, confirmed_at = current_timestamp, "
                        + "confirmed_by_subject = :subject, rejected_at = NULL, rejection_reason = NULL, "
                        + "version = version + 1, updated_at = current_timestamp WHERE appointment_id = :id")
                .param("id", appointmentId).param("method", method).param("subject", subject).update();
    }

    public void reject(UUID appointmentId, String reason) {
        update("status = 'disputed', rejected_at = current_timestamp, rejection_reason = :value", appointmentId, reason);
    }

    private void update(String assignment, UUID appointmentId, String value) {
        jdbc.sql("UPDATE appointment_payment SET " + assignment + ", version = version + 1, updated_at = current_timestamp "
                        + "WHERE appointment_id = :id")
                .param("id", appointmentId).param("value", value).update();
    }

    public void addEvent(UUID appointmentId, String actorRole, String actorSubject, String action, String reason) {
        jdbc.sql("""
                        INSERT INTO appointment_payment_event (appointment_id, actor_role, actor_subject, action, method, amount_tenge, reason)
                        SELECT appointment_id, :role, :subject, :action, method, amount_tenge, :reason
                        FROM appointment_payment WHERE appointment_id = :id
                        """)
                .param("id", appointmentId).param("role", actorRole).param("subject", actorSubject)
                .param("action", action).param("reason", reason).update();
    }
}
