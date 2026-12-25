package com.zangar.homeservices.payments.application;

import com.zangar.homeservices.payments.domain.PaymentModes;
import com.zangar.homeservices.web.ApiException;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import static com.zangar.homeservices.payments.application.ControlFinanceDtos.*;

/** Read side of the Control finance screens 061-066: bounded pages over payments, refunds and partner accruals. */
@Service
public class ControlFinanceService {
    static final ZoneId ZONE = ZoneId.of("Asia/Almaty");
    static final Set<String> STATUSES = Set.of("created", "processing", "succeeded", "failed", "cancelled", "refunded", "partially_refunded");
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
            + " (SELECT count(*) FROM payment_return r WHERE r.intent_id = pi.id AND r.state IN ('requested','sent','rejected'))";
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

    private final JdbcClient jdbc;

    private final PaymentModes modes;
    private final DirectReturns returns;

    public ControlFinanceService(JdbcClient jdbc, PaymentModes modes, DirectReturns returns) {
        this.jdbc = jdbc;
        this.modes = modes;
        this.returns = returns;
    }

    /** Local calendar day range [from, to] in the business time zone, as half-open timestamps. */
    record Range(OffsetDateTime from, OffsetDateTime to) {
        static Range of(LocalDate from, LocalDate to) {
            if (from != null && to != null && to.isBefore(from)) throw bad("to must not be before from");
            if (from != null && to != null && from.plusDays(366).isBefore(to)) throw bad("The period is limited to 366 days");
            return new Range(from == null ? null : from.atStartOfDay(ZONE).toOffsetDateTime(),
                    to == null ? null : to.plusDays(1).atStartOfDay(ZONE).toOffsetDateTime());
        }
    }

    static ApiException bad(String message) {
        return new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", message);
    }

    public static void page(int limit, int offset, int max) {
        if (limit < 1 || limit > max || offset < 0 || offset > 100_000) throw bad("Invalid page parameters");
    }

    static String text(String q) {
        String t = q == null ? "" : q.strip();
        if (t.length() > 120) throw bad("Search text is too long");
        return t;
    }

    private static String blank(String v) {
        return v == null || v.isBlank() ? null : v.strip();
    }

    private static String iso(OffsetDateTime t) {
        return t == null ? null : t.toString();
    }

    private static PaymentRow paymentRow(java.sql.ResultSet rs, int n) throws java.sql.SQLException {
        return new PaymentRow(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class), rs.getString(3), rs.getString(4),
                rs.getObject(5, UUID.class), rs.getString(6), rs.getString(7), rs.getString(8), rs.getInt(9), rs.getInt(10),
                rs.getInt(11), rs.getString(12), iso(rs.getObject(13, OffsetDateTime.class)), rs.getString(14), rs.getString(15),
                rs.getString(16), iso(rs.getObject(17, OffsetDateTime.class)), rs.getInt(18));
    }

    private static RefundRow refundRow(java.sql.ResultSet rs, int n) throws java.sql.SQLException {
        return new RefundRow(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class), rs.getString(3), rs.getString(4),
                rs.getString(5), rs.getString(6), rs.getString(7), rs.getInt(8), rs.getString(9), rs.getString(10),
                rs.getString(11), iso(rs.getObject(12, OffsetDateTime.class)));
    }

    @Transactional(readOnly = true)
    public PaymentPage payments(String status, String provider, String mode, String method, UUID partnerId, String q, LocalDate from, LocalDate to,
                         int limit, int offset) {
        page(limit, offset, 100);
        if (blank(status) != null && !STATUSES.contains(status)) throw bad("Unknown status");
        if (blank(provider) != null && provider.length() > 40) throw bad("Unknown provider");
        if (blank(mode) != null && !List.of(PaymentModes.DIRECT, PaymentModes.ONLINE).contains(mode)) throw bad("Unknown mode");
        if (blank(method) != null && !method.matches(DirectPayments.METHODS)) throw bad("Unknown method");
        Range r = Range.of(from, to);
        String text = text(q);
        var items = jdbc.sql(PAYMENT_COLS + PAYMENT_FROM + PAYMENT_WHERE + " ORDER BY pi.created_at DESC, pi.id DESC LIMIT :limit OFFSET :offset")
                .param("st", blank(status)).param("prov", blank(provider)).param("partner", partnerId).param("from", r.from()).param("to", r.to())
                .param("q", text).param("mode", blank(mode)).param("method", blank(method)).param("limit", limit).param("offset", offset).query(ControlFinanceService::paymentRow).list();
        var byStatus = jdbc.sql("SELECT pi.status, count(*)" + PAYMENT_FROM + PAYMENT_WHERE + " GROUP BY pi.status ORDER BY pi.status")
                .param("st", blank(status)).param("prov", blank(provider)).param("partner", partnerId).param("from", r.from()).param("to", r.to())
                .param("q", text).param("mode", blank(mode)).param("method", blank(method)).query((rs, n) -> new StatusCount(rs.getString(1), rs.getLong(2))).list();
        PaymentSummary summary = jdbc.sql("SELECT count(*), coalesce(sum(pi.amount_tenge) FILTER (WHERE pi.status IN " + CAPTURED + "), 0),"
                        + " coalesce(sum(pi.commission_tenge) FILTER (WHERE pi.status IN " + CAPTURED + "), 0), coalesce(sum(pi.refunded_tenge), 0),"
                        + " count(*) FILTER (WHERE pi.mode = 'direct' AND pi.status = 'processing')"
                        + PAYMENT_FROM + PAYMENT_WHERE)
                .param("st", blank(status)).param("prov", blank(provider)).param("partner", partnerId).param("from", r.from()).param("to", r.to())
                .param("q", text).param("mode", blank(mode)).param("method", blank(method)).query((rs, n) -> new PaymentSummary(rs.getLong(1), rs.getLong(2), rs.getLong(3), rs.getLong(4), byStatus, rs.getLong(5))).single();
        return new PaymentPage(summary.payments(), summary, items);
    }

    @Transactional(readOnly = true)
    public PaymentDetail payment(UUID intentId) {
        PaymentRow row = jdbc.sql(PAYMENT_COLS + PAYMENT_FROM + " WHERE pi.id = :id").param("id", intentId)
                .query(ControlFinanceService::paymentRow).optional()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "payment_not_found", "Payment not found"));
        var extra = jdbc.sql("SELECT consumer_subject, provider_ref FROM payment_intent WHERE id = :id").param("id", intentId)
                .query((rs, n) -> new String[] {rs.getString(1), rs.getString(2)}).single();
        List<Leg> legs = jdbc.sql("SELECT id, kind, amount_tenge, partner_id, provider, created_at FROM payment_settlement WHERE intent_id = :i ORDER BY created_at, id")
                .param("i", intentId).query((rs, n) -> new Leg(rs.getObject(1, UUID.class), rs.getString(2), rs.getInt(3),
                        rs.getObject(4, UUID.class), rs.getString(5), iso(rs.getObject(6, OffsetDateTime.class)))).list();
        int payable = 0;
        int commission = 0;
        for (Leg l : legs) {
            switch (l.kind()) {
                case "partner_payable" -> payable += l.amountTenge();
                case "partner_clawback" -> payable -= l.amountTenge();
                case "platform_commission" -> commission += l.amountTenge();
                case "commission_reversal" -> commission -= l.amountTenge();
                default -> { }
            }
        }
        // Only the facts Control needs; the raw provider payload is never returned.
        List<TimelineEvent> timeline = jdbc.sql("SELECT type, created_at, (payload->>'amountTenge')::integer, payload->>'actor', payload->>'reason', payload->>'actorRole'"
                        + " FROM payment_event WHERE intent_id = :i ORDER BY created_at, id").param("i", intentId)
                .query((rs, n) -> new TimelineEvent(rs.getString(1), iso(rs.getObject(2, OffsetDateTime.class)),
                        rs.getObject(3, Integer.class), rs.getString(4), rs.getString(5), rs.getString(6))).list();
        List<RefundRow> refunds = jdbc.sql(REFUND_COLS + REFUND_FROM + " WHERE e.type IN ('payment.refunded','payment.return_confirmed') AND e.intent_id = :i ORDER BY e.created_at, e.id")
                .param("i", intentId).query(ControlFinanceService::refundRow).list();
        int refundable = PaymentModes.DIRECT.equals(row.mode()) ? returns.returnable(intentId)
                : List.of("succeeded", "partially_refunded").contains(row.status()) ? row.amountTenge() - row.refundedTenge() : 0;
        return new PaymentDetail(row, extra[0], extra[1], payable, commission, refundable, legs, timeline, refunds,
                returns.of(intentId));
    }

    public PaymentModeView paymentMode() {
        var blockers = modes.onlineBlockers();
        return new PaymentModeView(modes.mode(), modes.provider(), 0, blockers.isEmpty(), blockers);
    }

    @Transactional(readOnly = true)
    public Reconciliation reconciliation() {
        Awaiting awaiting = jdbc.sql("SELECT count(*), coalesce(sum(amount_tenge), 0), min(claimed_at) FROM payment_intent"
                        + " WHERE mode = 'direct' AND status = 'processing'")
                .query((rs, n) -> new Awaiting(rs.getLong(1), rs.getLong(2), iso(rs.getObject(3, OffsetDateTime.class)))).single();
        Count unpaid = new Count(jdbc.sql("SELECT count(*) FROM booking_request b WHERE b.status = 'completed'"
                        + " AND EXISTS (SELECT 1 FROM completion_confirmation cc WHERE cc.booking_id = b.id)"
                        + " AND NOT EXISTS (SELECT 1 FROM payment_intent pi WHERE pi.order_id = b.id AND pi.status IN " + CAPTURED + ")")
                .query(Long.class).single());
        Received received = jdbc.sql("SELECT count(*), coalesce(sum(amount_tenge - refunded_tenge), 0),"
                        + " count(*) FILTER (WHERE confirmed_by_role = 'business'), count(*) FILTER (WHERE confirmed_by_role = 'specialist')"
                        + " FROM payment_intent WHERE mode = 'direct' AND status IN " + CAPTURED)
                .query((rs, n) -> new Received(rs.getLong(1), rs.getLong(2), rs.getLong(3), rs.getLong(4))).single();
        Count rejected = new Count(jdbc.sql("SELECT count(*) FROM payment_intent WHERE mode = 'direct' AND status = 'created'"
                + " AND rejected_at IS NOT NULL").query(Long.class).single());
        return new Reconciliation(awaiting, unpaid, received, rejected, openReturns("requested"), openReturns("sent"));
    }

    private Tally openReturns(String state) {
        return jdbc.sql("SELECT count(*), coalesce(sum(amount_tenge), 0) FROM payment_return WHERE state = :s").param("s", state)
                .query((rs, n) -> new Tally(rs.getLong(1), rs.getLong(2))).single();
    }

    @Transactional(readOnly = true)
    public RefundPage refunds(UUID partnerId, String q, LocalDate from, LocalDate to, int limit, int offset) {
        page(limit, offset, 100);
        Range r = Range.of(from, to);
        String text = text(q);
        var items = jdbc.sql(REFUND_COLS + REFUND_FROM + REFUND_WHERE + " ORDER BY e.created_at DESC, e.id DESC LIMIT :limit OFFSET :offset")
                .param("partner", partnerId).param("from", r.from()).param("to", r.to()).param("q", text)
                .param("limit", limit).param("offset", offset).query(ControlFinanceService::refundRow).list();
        long[] agg = jdbc.sql("SELECT count(*), coalesce(sum(coalesce((e.payload->>'amountTenge')::integer, 0)), 0)" + REFUND_FROM + REFUND_WHERE)
                .param("partner", partnerId).param("from", r.from()).param("to", r.to()).param("q", text)
                .query((rs, n) -> new long[] {rs.getLong(1), rs.getLong(2)}).single();
        return new RefundPage(agg[0], agg[1], items);
    }

    private static final String PAYOUT_SELECT = "SELECT s.partner_id, p.name,"
            + " coalesce(sum(s.amount_tenge) FILTER (WHERE s.kind = 'partner_payable'), 0),"
            + " coalesce(sum(s.amount_tenge) FILTER (WHERE s.kind = 'partner_clawback'), 0), count(*), max(s.created_at)"
            + " FROM payment_settlement s JOIN partner p ON p.id = s.partner_id WHERE s.kind IN " + LEG_KINDS
            + " AND (CAST(:from AS timestamptz) IS NULL OR s.created_at >= :from) AND (CAST(:to AS timestamptz) IS NULL OR s.created_at < :to)"
            + " AND (:q = '' OR strpos(lower(p.name), lower(:q)) > 0)";

    private static PayoutRow payoutRow(java.sql.ResultSet rs, int n) throws java.sql.SQLException {
        long payable = rs.getLong(3);
        long clawback = rs.getLong(4);
        return new PayoutRow(rs.getObject(1, UUID.class), rs.getString(2), payable, clawback, payable - clawback, rs.getLong(5),
                iso(rs.getObject(6, OffsetDateTime.class)));
    }

    @Transactional(readOnly = true)
    public PayoutPage payouts(String q, LocalDate from, LocalDate to, int limit, int offset) {
        page(limit, offset, 100);
        Range r = Range.of(from, to);
        String text = text(q);
        var items = jdbc.sql(PAYOUT_SELECT + " GROUP BY s.partner_id, p.name ORDER BY (coalesce(sum(s.amount_tenge) FILTER (WHERE s.kind = 'partner_payable'), 0)"
                        + " - coalesce(sum(s.amount_tenge) FILTER (WHERE s.kind = 'partner_clawback'), 0)) DESC, p.name, s.partner_id LIMIT :limit OFFSET :offset")
                .param("from", r.from()).param("to", r.to()).param("q", text).param("limit", limit).param("offset", offset)
                .query(ControlFinanceService::payoutRow).list();
        long[] agg = jdbc.sql("SELECT count(*), coalesce(sum(pay), 0), coalesce(sum(claw), 0) FROM (SELECT"
                        + " coalesce(sum(s.amount_tenge) FILTER (WHERE s.kind = 'partner_payable'), 0) AS pay,"
                        + " coalesce(sum(s.amount_tenge) FILTER (WHERE s.kind = 'partner_clawback'), 0) AS claw"
                        + " FROM payment_settlement s JOIN partner p ON p.id = s.partner_id WHERE s.kind IN " + LEG_KINDS
                        + " AND (CAST(:from AS timestamptz) IS NULL OR s.created_at >= :from) AND (CAST(:to AS timestamptz) IS NULL OR s.created_at < :to)"
                        + " AND (:q = '' OR strpos(lower(p.name), lower(:q)) > 0) GROUP BY s.partner_id) t")
                .param("from", r.from()).param("to", r.to()).param("q", text)
                .query((rs, n) -> new long[] {rs.getLong(1), rs.getLong(2), rs.getLong(3)}).single();
        return new PayoutPage(agg[0], agg[1], agg[2], agg[1] - agg[2], items);
    }

    @Transactional(readOnly = true)
    public PayoutDetail payout(UUID partnerId, LocalDate from, LocalDate to, int limit, int offset) {
        page(limit, offset, 100);
        Range r = Range.of(from, to);
        PayoutRow head = jdbc.sql(PAYOUT_SELECT + " AND s.partner_id = :partner GROUP BY s.partner_id, p.name")
                .param("from", r.from()).param("to", r.to()).param("q", "").param("partner", partnerId)
                .query(ControlFinanceService::payoutRow).optional().orElse(null);
        if (head == null) {
            String name = jdbc.sql("SELECT name FROM partner WHERE id = :id").param("id", partnerId).query(String.class).optional()
                    .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "partner_not_found", "Partner not found"));
            head = new PayoutRow(partnerId, name, 0, 0, 0, 0, null);
        }
        var legs = jdbc.sql("SELECT s.id, s.kind, s.amount_tenge, s.provider, s.created_at, s.intent_id, b.order_number FROM payment_settlement s"
                        + " JOIN payment_intent pi ON pi.id = s.intent_id JOIN booking_request b ON b.id = pi.order_id"
                        + " WHERE s.partner_id = :partner AND s.kind IN " + LEG_KINDS
                        + " AND (CAST(:from AS timestamptz) IS NULL OR s.created_at >= :from) AND (CAST(:to AS timestamptz) IS NULL OR s.created_at < :to)"
                        + " ORDER BY s.created_at DESC, s.id DESC LIMIT :limit OFFSET :offset")
                .param("partner", partnerId).param("from", r.from()).param("to", r.to()).param("limit", limit).param("offset", offset)
                .query((rs, n) -> new PayoutLeg(rs.getObject(1, UUID.class), rs.getString(2), rs.getInt(3), rs.getString(4),
                        iso(rs.getObject(5, OffsetDateTime.class)), rs.getObject(6, UUID.class), rs.getString(7))).list();
        return new PayoutDetail(head, head.legs(), legs);
    }

    // ---- export ----------------------------------------------------------------------------------------------------

    static final int EXPORT_MAX = 20_000;

    public record Export(String filename, List<String> header, List<List<Object>> rows, boolean truncated) {}

    @Transactional(readOnly = true)
    public Export export(String kind, LocalDate from, LocalDate to) {
        Range r = Range.of(from, to);
        String stamp = (from == null ? "all" : from.toString()) + "_" + (to == null ? "all" : to.toString());
        List<List<Object>> rows = new ArrayList<>();
        switch (kind) {
            case "payments" -> {
                jdbc.sql(PAYMENT_COLS + PAYMENT_FROM + " WHERE (CAST(:from AS timestamptz) IS NULL OR pi.created_at >= :from)"
                                + " AND (CAST(:to AS timestamptz) IS NULL OR pi.created_at < :to) ORDER BY pi.created_at DESC, pi.id DESC LIMIT " + (EXPORT_MAX + 1))
                        .param("from", r.from()).param("to", r.to()).query(ControlFinanceService::paymentRow).list().forEach(p -> rows.add(List.of(
                                p.createdAt(), p.orderNumber(), p.serviceTitle(), p.partnerName(), p.status(), p.provider(),
                                p.amountTenge(), p.commissionTenge(), p.refundedTenge(), p.currency(), p.intentId().toString(), p.mode(),
                                p.method() == null ? "" : p.method(), p.confirmedByRole() == null ? "" : p.confirmedByRole(),
                                p.confirmedAt() == null ? "" : p.confirmedAt())));
                return finish("payments-" + stamp, List.of("created_at", "order", "service", "partner", "status", "provider",
                        "amount_tenge", "commission_tenge", "refunded_tenge", "currency", "payment_id", "mode", "method",
                        "confirmed_by_role", "confirmed_at"), rows);
            }
            case "refunds" -> {
                jdbc.sql(REFUND_COLS + REFUND_FROM + " WHERE e.type IN ('payment.refunded','payment.return_confirmed') AND (CAST(:from AS timestamptz) IS NULL OR e.created_at >= :from)"
                                + " AND (CAST(:to AS timestamptz) IS NULL OR e.created_at < :to) ORDER BY e.created_at DESC, e.id DESC LIMIT " + (EXPORT_MAX + 1))
                        .param("from", r.from()).param("to", r.to()).query(ControlFinanceService::refundRow).list().forEach(x -> rows.add(List.of(
                                x.createdAt(), x.orderNumber(), x.serviceTitle(), x.partnerName(), x.amountTenge(),
                                x.actorName() == null ? (x.actorSubject() == null ? "" : x.actorSubject()) : x.actorName(),
                                x.reason() == null ? "" : x.reason(), x.intentId().toString())));
                return finish("refunds-" + stamp, List.of("created_at", "order", "service", "partner", "amount_tenge", "operator", "reason", "payment_id"), rows);
            }
            case "payouts" -> {
                jdbc.sql(PAYOUT_SELECT + " GROUP BY s.partner_id, p.name ORDER BY p.name, s.partner_id LIMIT " + (EXPORT_MAX + 1))
                        .param("from", r.from()).param("to", r.to()).param("q", "").query(ControlFinanceService::payoutRow).list()
                        .forEach(x -> rows.add(List.of(x.partnerName(), x.payableTenge(), x.clawbackTenge(), x.netTenge(), x.legs(),
                                x.lastAt() == null ? "" : x.lastAt(), x.partnerId().toString())));
                return finish("payouts-" + stamp, List.of("partner", "payable_tenge", "clawback_tenge", "net_tenge", "legs", "last_leg_at", "partner_id"), rows);
            }
            default -> throw bad("kind must be payments, refunds or payouts");
        }
    }

    private static Export finish(String name, List<String> header, List<List<Object>> rows) {
        boolean truncated = rows.size() > EXPORT_MAX;
        return new Export(name + ".csv", header, truncated ? new ArrayList<>(rows.subList(0, EXPORT_MAX)) : rows, truncated);
    }
}
