package com.zangar.homeservices.payments.infrastructure;

import com.zangar.homeservices.payments.application.IntentView;
import com.zangar.homeservices.payments.domain.IntentRow;
import com.zangar.homeservices.payments.domain.OrderMoney;
import com.zangar.homeservices.payments.domain.PaymentProvider;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;
import static com.zangar.homeservices.payments.domain.PaymentErrors.notFound;
import static com.zangar.homeservices.payments.infrastructure.SqlTimes.iso;

/** The {@code payment_intent} rows: reads, locks and status changes. */
@Repository
public class PaymentIntentRepository {
    static final String VIEW_COLUMNS = """
            pi.id, pi.order_id, b.order_number, pi.status, pi.amount_tenge, 0 AS commission_tenge,
            pi.refunded_tenge, pi.provider, pi.currency, pi.created_at, pi.mode, pi.method, pi.instructions,
            pi.discount_tenge, pi.promo_code, pi.claimed_at, pi.confirmed_at, pi.confirmed_by_role, pi.rejected_at, pi.rejection_reason, p.name AS partner_name,
            (SELECT count(*) FROM payment_return r WHERE r.intent_id = pi.id AND r.state IN ('requested','sent','rejected')) AS open_returns
            """;
    static final String VIEW_FROM = " " + """
            FROM payment_intent pi JOIN booking_request b ON b.id = pi.order_id JOIN partner p ON p.id = b.partner_id
            """;
    private static final String VIEW_SELECT = "SELECT " + VIEW_COLUMNS + VIEW_FROM;
    private static final String RAW_SELECT = """
            SELECT pi.id, pi.order_id, pi.consumer_subject, pi.provider, pi.provider_ref, pi.amount_tenge,
                   pi.commission_tenge, pi.refunded_tenge, pi.status, pi.currency, pi.idempotency_key, pi.commission_bps, pi.settlement_partner_id, pi.mode
            FROM payment_intent pi
            """;

    private final JdbcClient jdbc;

    public PaymentIntentRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    static IntentView view(ResultSet rs, int n) throws SQLException {
        return new IntentView(rs.getObject("id", UUID.class), rs.getObject("order_id", UUID.class), rs.getString("order_number"),
                rs.getString("status"), rs.getInt("amount_tenge"), rs.getInt("commission_tenge"), rs.getInt("refunded_tenge"),
                rs.getString("provider"), rs.getString("currency"), iso(rs, "created_at"), rs.getString("mode"), rs.getString("method"),
                rs.getString("instructions"), iso(rs, "claimed_at"), iso(rs, "confirmed_at"), rs.getString("confirmed_by_role"),
                iso(rs, "rejected_at"), rs.getString("rejection_reason"), rs.getString("partner_name"), rs.getInt("open_returns"),
                rs.getInt("discount_tenge"), rs.getString("promo_code"));
    }

    private static IntentRow raw(ResultSet rs, int n) throws SQLException {
        return new IntentRow(rs.getObject("id", UUID.class), rs.getObject("order_id", UUID.class), rs.getString("consumer_subject"),
                rs.getString("provider"), rs.getString("provider_ref"), rs.getInt("amount_tenge"), rs.getInt("commission_tenge"),
                rs.getInt("refunded_tenge"), rs.getString("status"), rs.getString("currency"), rs.getString("idempotency_key"),
                (Integer) rs.getObject("commission_bps"), rs.getObject("settlement_partner_id", UUID.class), rs.getString("mode"));
    }

    private Optional<IntentView> viewWhere(String where, String param, Object value) {
        return jdbc.sql(VIEW_SELECT + where).param(param, value).query(PaymentIntentRepository::view).optional();
    }

    public IntentView viewById(UUID id) {
        return viewWhere("WHERE pi.id = :v", "v", id)
                .orElseThrow(() -> notFound("payment_not_found", "Payment not found"));
    }

    public Optional<IntentRow> byId(UUID id) {
        return jdbc.sql(RAW_SELECT + "WHERE pi.id = :id")
                .param("id", id).query(PaymentIntentRepository::raw).optional();
    }

    public Optional<IntentRow> lockById(UUID id) {
        return jdbc.sql(RAW_SELECT + "WHERE pi.id = :id FOR UPDATE")
                .param("id", id).query(PaymentIntentRepository::raw).optional();
    }

    public Optional<IntentRow> lockByProviderRef(String provider, String providerRef) {
        return jdbc.sql(RAW_SELECT + "WHERE pi.provider = :p AND pi.provider_ref = :r FOR UPDATE")
                .param("p", provider).param("r", providerRef).query(PaymentIntentRepository::raw).optional();
    }

    public Optional<IntentRow> ownedIntent(String consumer, UUID id) {
        return jdbc.sql(RAW_SELECT + "WHERE pi.id = :id AND pi.consumer_subject = :c FOR UPDATE")
                .param("id", id).param("c", consumer).query(PaymentIntentRepository::raw).optional();
    }

    public boolean ownedBy(UUID intentId, String consumer) {
        return jdbc.sql("SELECT 1 FROM payment_intent WHERE id = :i AND consumer_subject = :c")
                .param("i", intentId).param("c", consumer).query(Integer.class).optional().isPresent();
    }

    public Optional<IntentView> replay(String consumer, String key) {
        return jdbc.sql(VIEW_SELECT + "WHERE pi.consumer_subject = :c AND pi.idempotency_key = :k")
                .param("c", consumer).param("k", key).query(PaymentIntentRepository::view).optional();
    }

    public Optional<IntentView> active(UUID orderId) {
        return viewWhere("WHERE pi.order_id = :v AND pi.status IN ('created', 'processing')", "v", orderId);
    }

    /** The paid attempt if there is one, else the newest. */
    public Optional<IntentView> latest(UUID orderId) {
        return jdbc.sql("SELECT " + VIEW_COLUMNS + VIEW_FROM
                        + "WHERE pi.order_id = :o ORDER BY (pi.confirmed_at IS NOT NULL OR pi.status = 'succeeded') DESC, pi.created_at DESC LIMIT 1")
                .param("o", orderId).query(PaymentIntentRepository::view).optional();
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

    /** Commission terms are snapshot on the row: later rule changes never rewrite history. */
    public void insertOnline(PaymentProvider.IntentDraft draft, String provider, String providerRef, String key, int bps,
                             UUID partner, Long revision, int discount, String promoCode) {
        jdbc.sql("""
                            INSERT INTO payment_intent(id, order_id, consumer_subject, provider, provider_ref, amount_tenge,
                                                       commission_tenge, status, idempotency_key, pricing_model, commission_bps, settlement_partner_id, commission_revision, discount_tenge, promo_code)
                            VALUES (:id, :order, :c, :provider, :ref, :amount, :commission, 'created', :key, 2, :bps, :partner, :revision, :discount, :code)
                            """)
                .param("id", draft.intentId()).param("order", draft.orderId()).param("c", draft.consumerSubject()).param("provider", provider)
                .param("ref", providerRef).param("amount", draft.amountTenge()).param("commission", draft.commissionTenge()).param("bps", bps).param("revision", revision)
                .param("partner", partner).param("key", key).param("discount", discount).param("code", promoCode).update();
    }

    public void insertDirect(UUID id, OrderMoney order, String key, String method, String instructions) {
        jdbc.sql("""
                        INSERT INTO payment_intent(id, order_id, consumer_subject, provider, amount_tenge, commission_tenge, status,
                                                   idempotency_key, pricing_model, commission_bps, settlement_partner_id, mode, method, instructions,
                                                   discount_tenge, promo_code)
                        VALUES (:id, :order, :c, 'direct', :amount, 0, 'created', :key, 2, 0, :partner, 'direct', :method, :instructions, :discount, :code)
                        """)
                .param("id", id).param("order", order.orderId()).param("c", order.consumer()).param("amount", order.amount())
                .param("key", key).param("partner", order.partnerId()).param("method", method).param("instructions", instructions)
                .param("discount", order.discount()).param("code", order.promoCode()).update();
    }

    public void changeMethod(UUID id, String method, String instructions) {
        jdbc.sql("UPDATE payment_intent SET method = :m, instructions = :i, updated_at = current_timestamp WHERE id = :id AND status = 'created'")
                .param("m", method).param("i", instructions).param("id", id).update();
    }

    /** The status a provider returned for a confirm or cancel. */
    public void updateStatus(UUID id, String status) {
        jdbc.sql("UPDATE payment_intent SET status = :st, updated_at = current_timestamp WHERE id = :id")
                .param("st", status).param("id", id).update();
    }

    public void markSucceeded(UUID id) {
        jdbc.sql("UPDATE payment_intent SET status = 'succeeded', updated_at = current_timestamp WHERE id = :id")
                .param("id", id).update();
    }

    public void markFailed(UUID id) {
        jdbc.sql("UPDATE payment_intent SET status = 'failed', updated_at = current_timestamp WHERE id = :id")
                .param("id", id).update();
    }

    public void markCancelled(UUID id) {
        jdbc.sql("UPDATE payment_intent SET status = 'cancelled', updated_at = current_timestamp WHERE id = :id")
                .param("id", id).update();
    }

    public void markProcessing(UUID id) {
        jdbc.sql("UPDATE payment_intent SET status = 'processing', updated_at = current_timestamp WHERE id = :id")
                .param("id", id).update();
    }

    /** The client reports a direct payment; the business still has to confirm it. */
    public void markClaimed(UUID id) {
        jdbc.sql("""
                        UPDATE payment_intent SET status = 'processing', claimed_at = clock_timestamp(), rejected_at = NULL,
                               rejection_reason = NULL, updated_at = current_timestamp WHERE id = :id
                        """).param("id", id).update();
    }

    public void markConfirmed(UUID id, String method, String actor, String actorRole) {
        jdbc.sql("""
                        UPDATE payment_intent SET status = 'succeeded', method = :m, confirmed_at = clock_timestamp(), confirmed_by = :a,
                               confirmed_by_role = :r, rejected_at = NULL, rejection_reason = NULL, updated_at = current_timestamp
                        WHERE id = :id
                        """)
                .param("m", method).param("a", actor).param("r", actorRole).param("id", id).update();
    }

    public void markRejected(UUID id, String reason) {
        jdbc.sql("""
                        UPDATE payment_intent SET status = 'created', rejected_at = clock_timestamp(), rejection_reason = :why,
                               updated_at = current_timestamp WHERE id = :id
                        """).param("why", reason).param("id", id).update();
    }

    public void recordRefunded(UUID id, int refunded, String status) {
        jdbc.sql("UPDATE payment_intent SET refunded_tenge = :r, status = :st, updated_at = current_timestamp WHERE id = :id")
                .param("r", refunded).param("st", status).param("id", id).update();
    }

    /** Serialises intent creation per consumer and idempotency key until the transaction ends. */
    public void lockKey(String lockKey) {
        jdbc.sql("SELECT pg_advisory_xact_lock(hashtextextended(:lockKey, 43))")
                .param("lockKey",lockKey).query((rs,n) -> true).single();
    }
}
