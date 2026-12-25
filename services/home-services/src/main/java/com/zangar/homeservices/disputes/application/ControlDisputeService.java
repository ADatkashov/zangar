package com.zangar.homeservices.disputes.application;

import com.zangar.homeservices.booking.application.Dtos.ResolveDispute;
import com.zangar.homeservices.disputes.application.ControlDisputeDtos.*;
import com.zangar.homeservices.web.ApiException;
import com.zangar.homeservices.web.ControlAudit;
import com.zangar.homeservices.web.ControlQuery;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Paged dispute queue and history, the dispute card with evidence, and the decision with an optional same-transaction refund. */
@Service
public class ControlDisputeService {
    private static final ZoneId ZONE = ZoneId.of("Asia/Almaty");
    private static final Set<String> STATUSES = Set.of("open", "resolved", "rejected", "cancelled");
    private static final Set<String> REASONS = Set.of("price", "quality", "no_show", "damage", "other");
    private static final String FROM = " FROM dispute d JOIN booking_request b ON b.id = d.booking_id JOIN service_offer o ON o.id = b.offer_id"
            + " JOIN partner p ON p.id = b.partner_id LEFT JOIN specialist sp ON sp.id = b.specialist_id";
    private static final String WHERE = " WHERE (CAST(:st AS text) IS NULL OR d.status = :st) AND (CAST(:rs AS text) IS NULL OR d.reason = :rs)"
            + " AND (CAST(:partner AS uuid) IS NULL OR b.partner_id = :partner)"
            + " AND (CAST(:from AS timestamptz) IS NULL OR d.created_at >= :from) AND (CAST(:to AS timestamptz) IS NULL OR d.created_at < :to)"
            + " AND (:q = '' OR strpos(lower(concat_ws(' ', b.order_number, o.title, p.name, sp.name, d.description)), lower(:q)) > 0)";

    private final JdbcClient jdbc;
    private final DisputeService disputes;
    private final ControlDisputeRefunds refunds;

    public ControlDisputeService(JdbcClient jdbc, DisputeService disputes, ControlDisputeRefunds refunds) {
        this.jdbc = jdbc;
        this.disputes = disputes;
        this.refunds = refunds;
    }

    private static String blank(String v) {
        return v == null || v.isBlank() ? null : v.strip();
    }

    private static String iso(OffsetDateTime t) {
        return t == null ? null : t.toString();
    }

    @Transactional(readOnly = true)
    public Page page(String status, String reason, UUID partnerId, String q, LocalDate from, LocalDate to, String sort, int limit, int offset) {
        ControlQuery.page(limit, offset, 100);
        check(status, reason, from, to);
        String order = switch (sort == null || sort.isBlank() ? "newest" : sort) {
            case "newest" -> "d.created_at DESC, d.id DESC";
            case "oldest" -> "d.created_at ASC, d.id ASC";
            default -> throw ControlQuery.invalid("sort must be newest or oldest");
        };
        OffsetDateTime f = start(from);
        OffsetDateTime t = end(to);
        String text = ControlQuery.text(q);
        var items = jdbc.sql("SELECT d.id, d.booking_id, b.order_number, o.title, p.name, sp.name, d.reason, d.status, left(d.description, 160),"
                        + " d.created_at, d.resolved_at, floor(extract(epoch FROM (coalesce(d.resolved_at, current_timestamp) - d.created_at)) / 3600)::bigint,"
                        + " (SELECT count(*) FROM dispute_message m WHERE m.dispute_id = d.id),"
                        + " (SELECT count(*) FROM thread_photo ph WHERE ph.dispute_id = d.id AND ph.dispute_message_id IS NOT NULL),"
                        + " b.price_type, b.price_from, b.currency"
                        + FROM + WHERE + " ORDER BY " + order + " LIMIT :limit OFFSET :offset")
                .param("st", blank(status)).param("rs", blank(reason)).param("partner", partnerId).param("from", f).param("to", t)
                .param("q", text).param("limit", limit).param("offset", offset)
                .query((rs, n) -> new Row(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class), rs.getString(3), rs.getString(4),
                        rs.getString(5), rs.getString(6), rs.getString(7), rs.getString(8), rs.getString(9),
                        iso(rs.getObject(10, OffsetDateTime.class)), iso(rs.getObject(11, OffsetDateTime.class)), rs.getLong(12),
                        rs.getLong(13), rs.getLong(14), rs.getString(15), rs.getObject(16, Integer.class), rs.getString(17))).list();
        long total = jdbc.sql("SELECT count(*)" + FROM + WHERE).param("st", blank(status)).param("rs", blank(reason)).param("partner", partnerId)
                .param("from", f).param("to", t).param("q", text).query(Long.class).single();
        Counts counts = jdbc.sql("SELECT count(*) FILTER (WHERE status = 'open'), count(*) FILTER (WHERE status = 'resolved'),"
                        + " count(*) FILTER (WHERE status = 'rejected'), count(*) FILTER (WHERE status = 'cancelled') FROM dispute")
                .query((rs, n) -> new Counts(rs.getLong(1), rs.getLong(2), rs.getLong(3), rs.getLong(4))).single();
        return new Page(total, counts, items);
    }

    static final int EXPORT_MAX = 20_000;

    public record Export(List<String> header, List<List<Object>> rows, boolean truncated) {}

    /** The queue under the same filters as CSV (ref 181). No client name or subject. */
    @Transactional
    public Export export(Jwt actor, String status, String reason, String q, LocalDate from, LocalDate to) {
        check(status, reason, from, to);
        List<List<Object>> rows = jdbc.sql("SELECT d.id, b.order_number, o.title, p.name, sp.name, d.reason, d.status, b.price_from, b.currency, d.created_at,"
                        + " d.resolved_at" + FROM + WHERE + " ORDER BY d.created_at DESC, d.id DESC LIMIT " + (EXPORT_MAX + 1))
                .param("st", blank(status)).param("rs", blank(reason)).param("partner", (UUID) null).param("from", start(from)).param("to", end(to))
                .param("q", ControlQuery.text(q)).query((rs, n) -> {
                    List<Object> row = new ArrayList<>();
                    for (int i = 1; i <= 11; i++) row.add(rs.getObject(i));
                    return row;
                }).list();
        ControlAudit.record(jdbc, actor, "dispute.export", "disputes");
        boolean truncated = rows.size() > EXPORT_MAX;
        return new Export(List.of("dispute_id", "order_number", "service", "company", "specialist", "reason", "status", "price_from", "currency",
                "created_at", "resolved_at"), truncated ? rows.subList(0, EXPORT_MAX) : rows, truncated);
    }

    private static Integer number(Object o) {
        return o == null ? null : ((Number) o).intValue();
    }

    private static void check(String status, String reason, LocalDate from, LocalDate to) {
        if (blank(status) != null && !STATUSES.contains(status)) throw ControlQuery.invalid("Unknown status");
        if (blank(reason) != null && !REASONS.contains(reason)) throw ControlQuery.invalid("Unknown reason");
        if (from != null && to != null && to.isBefore(from)) throw ControlQuery.invalid("to must not be before from");
    }

    private static OffsetDateTime start(LocalDate from) {
        return from == null ? null : from.atStartOfDay(ZONE).toOffsetDateTime();
    }

    private static OffsetDateTime end(LocalDate to) {
        return to == null ? null : to.plusDays(1).atStartOfDay(ZONE).toOffsetDateTime();
    }

    @Transactional(readOnly = true)
    public Detail detail(UUID id) {
        var head = jdbc.sql("SELECT d.id, d.booking_id, b.order_number, o.title, p.name, sp.name, d.consumer_subject, d.reason, d.description, d.status,"
                        + " d.resolution, d.resolved_by, op.display_name, d.created_at, d.resolved_at, b.status, b.price_type, b.price_from, b.currency,"
                        + " b.slot_start, b.partner_id, (SELECT count(*) FROM dispute_message m WHERE m.dispute_id = d.id)"
                        + FROM + " LEFT JOIN control_operator op ON op.subject = d.resolved_by WHERE d.id = :id")
                .param("id", id).query((rs, n) -> new Object[] {rs.getObject(1, UUID.class), rs.getObject(2, UUID.class), rs.getString(3),
                        rs.getString(4), rs.getString(5), rs.getString(6), rs.getString(7), rs.getString(8), rs.getString(9), rs.getString(10),
                        rs.getString(11), rs.getString(12), rs.getString(13), iso(rs.getObject(14, OffsetDateTime.class)),
                        iso(rs.getObject(15, OffsetDateTime.class)), rs.getString(16), rs.getString(17), rs.getObject(18, Integer.class),
                        rs.getString(19), iso(rs.getObject(20, OffsetDateTime.class)), rs.getObject(21, UUID.class), rs.getLong(22)})
                .optional().orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "dispute_not_found", "Dispute not found"));
        UUID bookingId = (UUID) head[1];
        List<Evidence> evidence = jdbc.sql("SELECT ph.id, ph.dispute_message_id, m.author_role, ph.content_type, ph.size_bytes, ph.created_at FROM thread_photo ph"
                        + " JOIN dispute_message m ON m.id = ph.dispute_message_id WHERE ph.dispute_id = :id AND ph.status = 'uploaded' ORDER BY ph.created_at, ph.id")
                .param("id", id).query((rs, n) -> new Evidence(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class), rs.getString(3),
                        rs.getString(4), rs.getInt(5), iso(rs.getObject(6, OffsetDateTime.class)))).list();
        Payment payment = jdbc.sql("SELECT id, status, provider, amount_tenge, refunded_tenge, currency,"
                        + " (SELECT sum(CASE kind WHEN 'platform_commission' THEN amount_tenge WHEN 'commission_reversal' THEN -amount_tenge END)"
                        + " FROM payment_settlement s WHERE s.intent_id = payment_intent.id),"
                        + " (SELECT sum(CASE kind WHEN 'partner_payable' THEN amount_tenge WHEN 'partner_clawback' THEN -amount_tenge END)"
                        + " FROM payment_settlement s WHERE s.intent_id = payment_intent.id),"
                        + " mode, (SELECT coalesce(sum(r.amount_tenge), 0) FROM payment_return r WHERE r.intent_id = payment_intent.id"
                        + " AND r.state IN ('requested','sent','rejected'))"
                        + " FROM payment_intent WHERE order_id = :o AND status IN ('succeeded','partially_refunded','refunded') ORDER BY created_at DESC LIMIT 1")
                .param("o", bookingId).query((rs, n) -> {
                    String st = rs.getString(2);
                    int amount = rs.getInt(4);
                    int refunded = rs.getInt(5);
                    boolean refundable = "succeeded".equals(st) || "partially_refunded".equals(st);
                    return new Payment(rs.getObject(1, UUID.class), st, rs.getString(3), amount, refunded, refundable ? amount - refunded - rs.getInt(10) : 0, rs.getString(6),
                            number(rs.getObject(7)), number(rs.getObject(8)), rs.getString(9));
                }).optional().orElse(null);
        long clientDisputes = jdbc.sql("SELECT count(*) FROM dispute WHERE consumer_subject = :c").param("c", head[6]).query(Long.class).single();
        long partnerDisputes = jdbc.sql("SELECT count(*) FROM dispute d JOIN booking_request b ON b.id = d.booking_id WHERE b.partner_id = :p")
                .param("p", head[20]).query(Long.class).single();
        return new Detail((UUID) head[0], bookingId, (String) head[2], (String) head[3], (String) head[4], (String) head[5], (String) head[6],
                (String) head[7], (String) head[8], (String) head[9], (String) head[10], (String) head[11], (String) head[12], (String) head[13],
                (String) head[14], (String) head[15], (String) head[16], (Integer) head[17], (String) head[18], (String) head[19], payment,
                (Long) head[21], evidence, clientDisputes, partnerDisputes);
    }

    /**
     * Decides an open dispute and, when {@code refundTenge} is set, returns that amount of the order's payment in the same transaction.
     * {@code key} makes the whole decision idempotent: a retry with the same key after success replays the stored outcome.
     */
    @Transactional
    public Decision decide(Jwt actor, UUID id, UUID key, String outcome, String resolution, Integer refundTenge) {
        jdbc.sql("SELECT id FROM dispute WHERE id = :id FOR UPDATE").param("id", id).query(UUID.class).optional()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "dispute_not_found", "Dispute not found"));
        String text = resolution == null ? "" : resolution.strip();
        String hash = ControlDisputeRefunds.hash(id, outcome, text, refundTenge);
        var prior = refunds.prior(actor.getSubject(), key, hash);
        if (prior.isPresent()) {
            return new Decision(detail(id), prior.get(), true, refunds.requestedBy(id, key));
        }
        if (refundTenge != null && !"resolved".equals(outcome)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "refund_requires_resolution", "A refund can accompany only a resolved dispute");
        }
        String status = jdbc.sql("SELECT status FROM dispute WHERE id = :id").param("id", id).query(String.class).single();
        if (!"open".equals(status)) {
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "The dispute is already decided");
        }
        if (refundTenge != null) {
            refunds.checkRefundable(id, refundTenge);
        }
        disputes.resolveDispute(actor.getSubject(), id, new ResolveDispute(outcome, text));
        var result = refundTenge == null ? new ControlDisputeRefunds.Result(0, 0) : refunds.refund(id, key, refundTenge, actor.getSubject(), text);
        refunds.record(actor.getSubject(), key, id, hash, outcome, result.refundedTenge());
        ControlAudit.record(jdbc, actor, "dispute." + outcome, id);
        return new Decision(detail(id), result.refundedTenge(), false, result.returnRequestedTenge());
    }
}
