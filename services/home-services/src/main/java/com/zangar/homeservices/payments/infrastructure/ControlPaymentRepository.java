package com.zangar.homeservices.payments.infrastructure;

import com.zangar.homeservices.payments.application.control.ControlFinanceDtos.*;
import com.zangar.homeservices.payments.domain.FinanceQuery;
import com.zangar.homeservices.web.ControlAudit;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Repository;
import static com.zangar.homeservices.payments.infrastructure.SqlTimes.iso;

/** Control's payment screens (061-063): list, detail, reconciliation and the operator audit. */
@Repository
public class ControlPaymentRepository {
    private static final String CAPTURED = "('succeeded','partially_refunded','refunded')";
    private static final String PAYMENT_FROM = " FROM payment_intent pi JOIN booking_request b ON b.id = pi.order_id "
            + "JOIN service_offer o ON o.id = b.offer_id JOIN partner p ON p.id = b.partner_id";
    private static final String PAYMENT_WHERE = " WHERE (CAST(:st AS text) IS NULL OR pi.status = :st)"
            + " AND (CAST(:prov AS text) IS NULL OR pi.provider = :prov) AND (CAST(:partner AS uuid) IS NULL OR b.partner_id = :partner)"
            + " AND (CAST(:from AS timestamptz) IS NULL OR pi.created_at >= :from) AND (CAST(:to AS timestamptz) IS NULL OR pi.created_at < :to)"
            + " AND (CAST(:mode AS text) IS NULL OR pi.mode = :mode) AND (CAST(:method AS text) IS NULL OR pi.method = :method)"
            + " AND (:q = '' OR strpos(lower(concat_ws(' ', b.order_number, o.title, p.name)), lower(:q)) > 0)";
    private static final String PAYMENT_COLS = "SELECT pi.id, pi.order_id, b.order_number, o.title, b.partner_id, p.name, pi.status, pi.provider,"
            + " pi.amount_tenge, pi.commission_tenge, pi.refunded_tenge, pi.currency, pi.created_at, pi.mode, pi.method,"
            + " pi.confirmed_by_role, pi.confirmed_at,"
            + " (SELECT count(*) FROM payment_return r WHERE r.intent_id = pi.id AND r.state IN ('requested','sent','rejected')),"
            + " pi.discount_tenge, pi.promo_code";

    /** Filters of the payment list; a null field does not filter. */
    public record Filter(String status, String provider, UUID partnerId, FinanceQuery.Range range, String q, String mode, String method) {}

    public record Parties(String consumerSubject, String providerRef) {}

    private final JdbcClient jdbc;

    public ControlPaymentRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    private static PaymentRow paymentRow(java.sql.ResultSet rs, int n) throws java.sql.SQLException {
        return new PaymentRow(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class), rs.getString(3), rs.getString(4),
                rs.getObject(5, UUID.class), rs.getString(6), rs.getString(7), rs.getString(8), rs.getInt(9), rs.getInt(10),
                rs.getInt(11), rs.getString(12), iso(rs, 13), rs.getString(14), rs.getString(15),
                rs.getString(16), iso(rs, 17), rs.getInt(18), rs.getInt(19), rs.getString(20));
    }

    private JdbcClient.StatementSpec filtered(String sql, Filter f) {
        return jdbc.sql(sql)
                .param("st", f.status()).param("prov", f.provider()).param("partner", f.partnerId()).param("from", f.range().from()).param("to", f.range().to())
                .param("q", f.q()).param("mode", f.mode()).param("method", f.method());
    }

    public List<PaymentRow> page(Filter filter, int limit, int offset) {
        return filtered(PAYMENT_COLS + PAYMENT_FROM + PAYMENT_WHERE + " ORDER BY pi.created_at DESC, pi.id DESC LIMIT :limit OFFSET :offset", filter)
                .param("limit", limit).param("offset", offset).query(ControlPaymentRepository::paymentRow).list();
    }

    /** Totals over every matching row, not only the page. */
    public PaymentSummary summary(Filter filter) {
        var byStatus = filtered("SELECT pi.status, count(*)" + PAYMENT_FROM + PAYMENT_WHERE + " GROUP BY pi.status ORDER BY pi.status", filter)
                .query((rs, n) -> new StatusCount(rs.getString(1), rs.getLong(2))).list();
        return filtered("SELECT count(*), coalesce(sum(pi.amount_tenge) FILTER (WHERE pi.status IN " + CAPTURED + "), 0),"
                        + " coalesce(sum(pi.commission_tenge) FILTER (WHERE pi.status IN " + CAPTURED + "), 0), coalesce(sum(pi.refunded_tenge), 0),"
                        + " count(*) FILTER (WHERE pi.mode = 'direct' AND pi.status = 'processing')"
                        + PAYMENT_FROM + PAYMENT_WHERE, filter)
                .query((rs, n) -> new PaymentSummary(rs.getLong(1), rs.getLong(2), rs.getLong(3), rs.getLong(4), byStatus, rs.getLong(5))).single();
    }

    public Optional<PaymentRow> row(UUID intentId) {
        return jdbc.sql(PAYMENT_COLS + PAYMENT_FROM + " WHERE pi.id = :id").param("id", intentId)
                .query(ControlPaymentRepository::paymentRow).optional();
    }

    /** Newest first, filtered by creation time only, at most {@code limit} rows. */
    public List<PaymentRow> export(FinanceQuery.Range r, int limit) {
        return jdbc.sql(PAYMENT_COLS + PAYMENT_FROM + " WHERE (CAST(:from AS timestamptz) IS NULL OR pi.created_at >= :from)"
                        + " AND (CAST(:to AS timestamptz) IS NULL OR pi.created_at < :to) ORDER BY pi.created_at DESC, pi.id DESC LIMIT " + limit)
                .param("from", r.from()).param("to", r.to()).query(ControlPaymentRepository::paymentRow).list();
    }

    public Parties parties(UUID intentId) {
        return jdbc.sql("SELECT consumer_subject, provider_ref FROM payment_intent WHERE id = :id").param("id", intentId)
                .query((rs, n) -> new Parties(rs.getString(1), rs.getString(2))).single();
    }

    public List<Leg> legs(UUID intentId) {
        return jdbc.sql("SELECT id, kind, amount_tenge, partner_id, provider, created_at FROM payment_settlement WHERE intent_id = :i ORDER BY created_at, id")
                .param("i", intentId).query((rs, n) -> new Leg(rs.getObject(1, UUID.class), rs.getString(2), rs.getInt(3),
                        rs.getObject(4, UUID.class), rs.getString(5), iso(rs, 6))).list();
    }

    /** Only the facts Control needs; the raw provider payload is never returned. */
    public List<TimelineEvent> timeline(UUID intentId) {
        return jdbc.sql("SELECT type, created_at, (payload->>'amountTenge')::integer, payload->>'actor', payload->>'reason', payload->>'actorRole'"
                        + " FROM payment_event WHERE intent_id = :i ORDER BY created_at, id").param("i", intentId)
                .query((rs, n) -> new TimelineEvent(rs.getString(1), iso(rs, 2),
                        rs.getObject(3, Integer.class), rs.getString(4), rs.getString(5), rs.getString(6))).list();
    }

    public Awaiting awaitingConfirmation() {
        return jdbc.sql("SELECT count(*), coalesce(sum(amount_tenge), 0), min(claimed_at) FROM payment_intent"
                        + " WHERE mode = 'direct' AND status = 'processing'")
                .query((rs, n) -> new Awaiting(rs.getLong(1), rs.getLong(2), iso(rs, 3))).single();
    }

    public Count unpaidCompleted() {
        return new Count(jdbc.sql("SELECT count(*) FROM booking_request b WHERE b.status = 'completed'"
                        + " AND EXISTS (SELECT 1 FROM completion_confirmation cc WHERE cc.booking_id = b.id)"
                        + " AND NOT EXISTS (SELECT 1 FROM payment_intent pi WHERE pi.order_id = b.id AND pi.status IN " + CAPTURED + ")")
                .query(Long.class).single());
    }

    public Received received() {
        return jdbc.sql("SELECT count(*), coalesce(sum(amount_tenge - refunded_tenge), 0),"
                        + " count(*) FILTER (WHERE confirmed_by_role = 'business'), count(*) FILTER (WHERE confirmed_by_role = 'specialist')"
                        + " FROM payment_intent WHERE mode = 'direct' AND status IN " + CAPTURED)
                .query((rs, n) -> new Received(rs.getLong(1), rs.getLong(2), rs.getLong(3), rs.getLong(4))).single();
    }

    public Count rejected() {
        return new Count(jdbc.sql("SELECT count(*) FROM payment_intent WHERE mode = 'direct' AND status = 'created'"
                + " AND rejected_at IS NOT NULL").query(Long.class).single());
    }

    public Tally openReturns(String state) {
        return jdbc.sql("SELECT count(*), coalesce(sum(amount_tenge), 0) FROM payment_return WHERE state = :s").param("s", state)
                .query((rs, n) -> new Tally(rs.getLong(1), rs.getLong(2))).single();
    }

    public Optional<String> mode(UUID intentId) {
        return jdbc.sql("SELECT mode FROM payment_intent WHERE id = :i").param("i", intentId).query(String.class).optional();
    }

    /** The same intent lock the refund and the return take, held before the replay check. */
    public void lock(UUID intentId) {
        jdbc.sql("SELECT 1 FROM payment_intent WHERE id = :i FOR UPDATE").param("i", intentId).query(Integer.class).optional();
    }

    /** True when this Idempotency-Key already produced a return (direct) or a refund (online). */
    public boolean refundKeyUsed(UUID intentId, UUID key, boolean direct) {
        return jdbc.sql(direct ? "SELECT count(*) FROM payment_return WHERE intent_id = :i AND request_key = :k"
                        : "SELECT count(*) FROM payment_event WHERE intent_id = :i AND refund_key = :k")
                .param("i", intentId).param("k", key).query(Long.class).single() > 0;
    }

    public void audit(Jwt actor, String action, Object resource) {
        ControlAudit.record(jdbc, actor, action, resource);
    }
}
