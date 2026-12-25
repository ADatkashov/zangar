package com.zangar.homeservices.payments.infrastructure;

import com.zangar.homeservices.payments.application.control.ControlFinanceDtos.*;
import com.zangar.homeservices.payments.domain.FinanceQuery;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;
import static com.zangar.homeservices.payments.infrastructure.SqlTimes.iso;

/** Control's refunds and partner accrual screens (064-066). */
@Repository
public class ControlAccrualRepository {
    private static final String REFUND_FROM = " FROM payment_event e JOIN payment_intent pi ON pi.id = e.intent_id "
            + "JOIN booking_request b ON b.id = pi.order_id JOIN service_offer o ON o.id = b.offer_id JOIN partner p ON p.id = b.partner_id "
            + "LEFT JOIN control_operator op ON op.subject = e.payload->>'actor'";
    private static final String REFUND_WHERE = " WHERE e.type IN ('payment.refunded','payment.return_confirmed')"
            + " AND (CAST(:partner AS uuid) IS NULL OR b.partner_id = :partner)"
            + " AND (CAST(:from AS timestamptz) IS NULL OR e.created_at >= :from) AND (CAST(:to AS timestamptz) IS NULL OR e.created_at < :to)"
            + " AND (:q = '' OR strpos(lower(concat_ws(' ', b.order_number, o.title, p.name)), lower(:q)) > 0)";
    private static final String REFUND_COLS = "SELECT e.id, pi.id, b.order_number, o.title, p.name, pi.provider, pi.status,"
            + " coalesce((e.payload->>'amountTenge')::integer, 0),"
            + " CASE WHEN e.payload->>'actorRole' = 'consumer' THEN NULL ELSE e.payload->>'actor' END, op.display_name, e.payload->>'reason', e.created_at";
    private static final String LEG_KINDS = "('partner_payable','partner_clawback')";
    private static final String PAYOUT_SELECT = "SELECT s.partner_id, p.name,"
            + " coalesce(sum(s.amount_tenge) FILTER (WHERE s.kind = 'partner_payable'), 0),"
            + " coalesce(sum(s.amount_tenge) FILTER (WHERE s.kind = 'partner_clawback'), 0), count(*), max(s.created_at)"
            + " FROM payment_settlement s JOIN partner p ON p.id = s.partner_id WHERE s.kind IN " + LEG_KINDS
            + " AND (CAST(:from AS timestamptz) IS NULL OR s.created_at >= :from) AND (CAST(:to AS timestamptz) IS NULL OR s.created_at < :to)"
            + " AND (:q = '' OR strpos(lower(p.name), lower(:q)) > 0)";

    public record RefundTotals(long count, long refundedTenge) {}

    public record PayoutTotals(long partners, long payableTenge, long clawbackTenge) {}

    private final JdbcClient jdbc;

    public ControlAccrualRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    private static RefundRow refundRow(java.sql.ResultSet rs, int n) throws java.sql.SQLException {
        return new RefundRow(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class), rs.getString(3), rs.getString(4),
                rs.getString(5), rs.getString(6), rs.getString(7), rs.getInt(8), rs.getString(9), rs.getString(10),
                rs.getString(11), iso(rs, 12));
    }

    private static PayoutRow payoutRow(java.sql.ResultSet rs, int n) throws java.sql.SQLException {
        long payable = rs.getLong(3);
        long clawback = rs.getLong(4);
        return new PayoutRow(rs.getObject(1, UUID.class), rs.getString(2), payable, clawback, payable - clawback, rs.getLong(5),
                iso(rs, 6));
    }

    public List<RefundRow> refunds(UUID partnerId, String q, FinanceQuery.Range r, int limit, int offset) {
        return jdbc.sql(REFUND_COLS + REFUND_FROM + REFUND_WHERE + " ORDER BY e.created_at DESC, e.id DESC LIMIT :limit OFFSET :offset")
                .param("partner", partnerId).param("from", r.from()).param("to", r.to()).param("q", q)
                .param("limit", limit).param("offset", offset).query(ControlAccrualRepository::refundRow).list();
    }

    public RefundTotals refundTotals(UUID partnerId, String q, FinanceQuery.Range r) {
        return jdbc.sql("SELECT count(*), coalesce(sum(coalesce((e.payload->>'amountTenge')::integer, 0)), 0)" + REFUND_FROM + REFUND_WHERE)
                .param("partner", partnerId).param("from", r.from()).param("to", r.to()).param("q", q)
                .query((rs, n) -> new RefundTotals(rs.getLong(1), rs.getLong(2))).single();
    }

    public List<RefundRow> refundsOf(UUID intentId) {
        return jdbc.sql(REFUND_COLS + REFUND_FROM + " WHERE e.type IN ('payment.refunded','payment.return_confirmed') AND e.intent_id = :i ORDER BY e.created_at, e.id")
                .param("i", intentId).query(ControlAccrualRepository::refundRow).list();
    }

    public List<RefundRow> exportRefunds(FinanceQuery.Range r, int limit) {
        return jdbc.sql(REFUND_COLS + REFUND_FROM + " WHERE e.type IN ('payment.refunded','payment.return_confirmed') AND (CAST(:from AS timestamptz) IS NULL OR e.created_at >= :from)"
                        + " AND (CAST(:to AS timestamptz) IS NULL OR e.created_at < :to) ORDER BY e.created_at DESC, e.id DESC LIMIT " + limit)
                .param("from", r.from()).param("to", r.to()).query(ControlAccrualRepository::refundRow).list();
    }

    public List<PayoutRow> payouts(String q, FinanceQuery.Range r, int limit, int offset) {
        return jdbc.sql(PAYOUT_SELECT + " GROUP BY s.partner_id, p.name ORDER BY (coalesce(sum(s.amount_tenge) FILTER (WHERE s.kind = 'partner_payable'), 0)"
                        + " - coalesce(sum(s.amount_tenge) FILTER (WHERE s.kind = 'partner_clawback'), 0)) DESC, p.name, s.partner_id LIMIT :limit OFFSET :offset")
                .param("from", r.from()).param("to", r.to()).param("q", q).param("limit", limit).param("offset", offset)
                .query(ControlAccrualRepository::payoutRow).list();
    }

    public PayoutTotals payoutTotals(String q, FinanceQuery.Range r) {
        return jdbc.sql("SELECT count(*), coalesce(sum(pay), 0), coalesce(sum(claw), 0) FROM (SELECT"
                        + " coalesce(sum(s.amount_tenge) FILTER (WHERE s.kind = 'partner_payable'), 0) AS pay,"
                        + " coalesce(sum(s.amount_tenge) FILTER (WHERE s.kind = 'partner_clawback'), 0) AS claw"
                        + " FROM payment_settlement s JOIN partner p ON p.id = s.partner_id WHERE s.kind IN " + LEG_KINDS
                        + " AND (CAST(:from AS timestamptz) IS NULL OR s.created_at >= :from) AND (CAST(:to AS timestamptz) IS NULL OR s.created_at < :to)"
                        + " AND (:q = '' OR strpos(lower(p.name), lower(:q)) > 0) GROUP BY s.partner_id) t")
                .param("from", r.from()).param("to", r.to()).param("q", q)
                .query((rs, n) -> new PayoutTotals(rs.getLong(1), rs.getLong(2), rs.getLong(3))).single();
    }

    public Optional<PayoutRow> payout(UUID partnerId, FinanceQuery.Range r) {
        return jdbc.sql(PAYOUT_SELECT + " AND s.partner_id = :partner GROUP BY s.partner_id, p.name")
                .param("from", r.from()).param("to", r.to()).param("q", "").param("partner", partnerId)
                .query(ControlAccrualRepository::payoutRow).optional();
    }

    public Optional<String> partnerName(UUID partnerId) {
        return jdbc.sql("SELECT name FROM partner WHERE id = :id").param("id", partnerId).query(String.class).optional();
    }

    public List<PayoutLeg> payoutLegs(UUID partnerId, FinanceQuery.Range r, int limit, int offset) {
        return jdbc.sql("SELECT s.id, s.kind, s.amount_tenge, s.provider, s.created_at, s.intent_id, b.order_number FROM payment_settlement s"
                        + " JOIN payment_intent pi ON pi.id = s.intent_id JOIN booking_request b ON b.id = pi.order_id"
                        + " WHERE s.partner_id = :partner AND s.kind IN " + LEG_KINDS
                        + " AND (CAST(:from AS timestamptz) IS NULL OR s.created_at >= :from) AND (CAST(:to AS timestamptz) IS NULL OR s.created_at < :to)"
                        + " ORDER BY s.created_at DESC, s.id DESC LIMIT :limit OFFSET :offset")
                .param("partner", partnerId).param("from", r.from()).param("to", r.to()).param("limit", limit).param("offset", offset)
                .query((rs, n) -> new PayoutLeg(rs.getObject(1, UUID.class), rs.getString(2), rs.getInt(3), rs.getString(4),
                        iso(rs, 5), rs.getObject(6, UUID.class), rs.getString(7))).list();
    }

    public List<PayoutRow> exportPayouts(FinanceQuery.Range r, int limit) {
        return jdbc.sql(PAYOUT_SELECT + " GROUP BY s.partner_id, p.name ORDER BY p.name, s.partner_id LIMIT " + limit)
                .param("from", r.from()).param("to", r.to()).param("q", "").query(ControlAccrualRepository::payoutRow).list();
    }
}
