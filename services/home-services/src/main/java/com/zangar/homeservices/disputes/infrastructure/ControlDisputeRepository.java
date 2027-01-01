package com.zangar.homeservices.disputes.infrastructure;

import com.zangar.homeservices.disputes.application.ControlDisputeDtos.*;
import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;
import static com.zangar.homeservices.shared.Texts.blankToNull;

/** The Control dispute queue, export and card reads. */
@Repository
public class ControlDisputeRepository {
    private static final String FROM = " FROM dispute d JOIN booking_request b ON b.id = d.booking_id JOIN service_offer o ON o.id = b.offer_id"
            + " JOIN partner p ON p.id = b.partner_id LEFT JOIN specialist sp ON sp.id = b.specialist_id";
    private static final String WHERE = " WHERE (CAST(:st AS text) IS NULL OR d.status = :st) AND (CAST(:rs AS text) IS NULL OR d.reason = :rs)"
            + " AND (CAST(:partner AS uuid) IS NULL OR b.partner_id = :partner)"
            + " AND (CAST(:from AS timestamptz) IS NULL OR d.created_at >= :from) AND (CAST(:to AS timestamptz) IS NULL OR d.created_at < :to)"
            + " AND (:q = '' OR strpos(lower(concat_ws(' ', b.order_number, o.title, p.name, sp.name, d.description)), lower(:q)) > 0)";

    private final JdbcClient jdbc;

    ControlDisputeRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    private static String iso(OffsetDateTime t) {
        return t == null ? null : t.toString();
    }

    /** {@code order} is one of the fixed ORDER BY clauses the service picks; {@code text} is the normalised search string. */
    public Page page(String status, String reason, UUID partnerId, String text, OffsetDateTime f, OffsetDateTime t, String order,
                     int limit, int offset) {
        var items = jdbc.sql("SELECT d.id, d.booking_id, b.order_number, o.title, p.name, sp.name, d.reason, d.status, left(d.description, 160),"
                        + " d.created_at, d.resolved_at, floor(extract(epoch FROM (coalesce(d.resolved_at, current_timestamp) - d.created_at)) / 3600)::bigint,"
                        + " (SELECT count(*) FROM dispute_message m WHERE m.dispute_id = d.id),"
                        + " (SELECT count(*) FROM thread_photo ph WHERE ph.dispute_id = d.id AND ph.dispute_message_id IS NOT NULL),"
                        + " b.price_type, b.price_from, b.currency"
                        + FROM + WHERE + " ORDER BY " + order + " LIMIT :limit OFFSET :offset")
                .param("st", blankToNull(status)).param("rs", blankToNull(reason)).param("partner", partnerId).param("from", f).param("to", t)
                .param("q", text).param("limit", limit).param("offset", offset)
                .query((rs, n) -> new Row(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class), rs.getString(3), rs.getString(4),
                        rs.getString(5), rs.getString(6), rs.getString(7), rs.getString(8), rs.getString(9),
                        iso(rs.getObject(10, OffsetDateTime.class)), iso(rs.getObject(11, OffsetDateTime.class)), rs.getLong(12),
                        rs.getLong(13), rs.getLong(14), rs.getString(15), rs.getObject(16, Integer.class), rs.getString(17))).list();
        long total = jdbc.sql("SELECT count(*)" + FROM + WHERE).param("st", blankToNull(status)).param("rs", blankToNull(reason)).param("partner", partnerId)
                .param("from", f).param("to", t).param("q", text).query(Long.class).single();
        Counts counts = jdbc.sql("SELECT count(*) FILTER (WHERE status = 'open'), count(*) FILTER (WHERE status = 'resolved'),"
                        + " count(*) FILTER (WHERE status = 'rejected'), count(*) FILTER (WHERE status = 'cancelled') FROM dispute")
                .query((rs, n) -> new Counts(rs.getLong(1), rs.getLong(2), rs.getLong(3), rs.getLong(4))).single();
        return new Page(total, counts, items);
    }

    public List<List<Object>> export(String status, String reason, OffsetDateTime from, OffsetDateTime to, String text, int max) {
        return jdbc.sql("SELECT d.id, b.order_number, o.title, p.name, sp.name, d.reason, d.status, b.price_from, b.currency, d.created_at,"
                        + " d.resolved_at" + FROM + WHERE + " ORDER BY d.created_at DESC, d.id DESC LIMIT " + (max + 1))
                .param("st", blankToNull(status)).param("rs", blankToNull(reason)).param("partner", (UUID) null).param("from", from).param("to", to)
                .param("q", text).query((rs, n) -> {
                    List<Object> row = new ArrayList<>();
                    for (int i = 1; i <= 11; i++) row.add(rs.getObject(i));
                    return row;
                }).list();
    }

    private static Integer number(Object o) {
        return o == null ? null : ((Number) o).intValue();
    }

    public Optional<Detail> detail(UUID id) {
        var head = jdbc.sql("SELECT d.id, d.booking_id, b.order_number, o.title, p.name, sp.name, d.consumer_subject, d.reason, d.description, d.status,"
                        + " d.resolution, d.resolved_by, op.display_name, d.created_at, d.resolved_at, b.status, b.price_type, b.price_from, b.currency,"
                        + " b.slot_start, b.partner_id, (SELECT count(*) FROM dispute_message m WHERE m.dispute_id = d.id), d.opened_by"
                        + FROM + " LEFT JOIN control_operator op ON op.subject = d.resolved_by WHERE d.id = :id")
                .param("id", id).query((rs, n) -> new Object[] {rs.getObject(1, UUID.class), rs.getObject(2, UUID.class), rs.getString(3),
                        rs.getString(4), rs.getString(5), rs.getString(6), rs.getString(7), rs.getString(8), rs.getString(9), rs.getString(10),
                        rs.getString(11), rs.getString(12), rs.getString(13), iso(rs.getObject(14, OffsetDateTime.class)),
                        iso(rs.getObject(15, OffsetDateTime.class)), rs.getString(16), rs.getString(17), rs.getObject(18, Integer.class),
                        rs.getString(19), iso(rs.getObject(20, OffsetDateTime.class)), rs.getObject(21, UUID.class), rs.getLong(22), rs.getString(23)})
                .optional().orElse(null);
        if (head == null) return Optional.empty();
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
        long clientDisputes = jdbc.sql("SELECT count(*) FROM dispute WHERE consumer_subject = :c AND opened_by = 'consumer'").param("c", head[6]).query(Long.class).single();
        long partnerDisputes = jdbc.sql("SELECT count(*) FROM dispute d JOIN booking_request b ON b.id = d.booking_id WHERE b.partner_id = :p")
                .param("p", head[20]).query(Long.class).single();
        return Optional.of(new Detail((UUID) head[0], bookingId, (String) head[2], (String) head[3], (String) head[4], (String) head[5], (String) head[6],
                (String) head[7], (String) head[8], (String) head[9], (String) head[10], (String) head[11], (String) head[12], (String) head[13],
                (String) head[14], (String) head[15], (String) head[16], (Integer) head[17], (String) head[18], (String) head[19], payment,
                (Long) head[21], evidence, clientDisputes, partnerDisputes,
                (String) head[22]));
    }

    public Optional<UUID> lock(UUID id) {
        return jdbc.sql("SELECT id FROM dispute WHERE id = :id FOR UPDATE").param("id", id).query(UUID.class).optional();
    }

    public String status(UUID id) {
        return jdbc.sql("SELECT status FROM dispute WHERE id = :id").param("id", id).query(String.class).single();
    }
}
