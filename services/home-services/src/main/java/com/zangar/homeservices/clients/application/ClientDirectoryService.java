package com.zangar.homeservices.clients.application;

import com.zangar.homeservices.clients.application.ClientDtos.*;
import com.zangar.homeservices.operators.application.ControlAuditLog;
import com.zangar.homeservices.operators.application.OperatorDirectory;
import com.zangar.homeservices.operators.domain.OperatorRole;
import com.zangar.homeservices.web.ApiException;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.OffsetDateTime;
import java.util.LinkedHashMap;
import java.util.Map;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Read side of the client directory (slots 010-013). Every personal view is audited (ADR-017). */
@Service
public class ClientDirectoryService {
    private final JdbcClient db;
    private final OperatorDirectory operators;
    private final ControlAuditLog audit;

    public ClientDirectoryService(JdbcClient db, OperatorDirectory operators, ControlAuditLog audit) {
        this.db = db;
        this.operators = operators;
        this.audit = audit;
    }

    @Transactional
    public ClientOverview overview(Jwt actor, String subject) {
        String name = db.sql("SELECT display_name FROM user_profile WHERE subject = :s").param("s", subject).query(String.class).optional().orElse(null);
        Block block = db.sql("SELECT reason, blocked_at, blocked_by FROM control_client_block WHERE subject = :s").param("s", subject)
                .query((rs, i) -> new Block(rs.getString(1), iso(rs, 2), rs.getString(3))).optional().orElse(null);
        Map<String, Long> byStatus = new LinkedHashMap<>();
        db.sql("SELECT status, count(*) FROM booking_request WHERE consumer_subject = :s GROUP BY status ORDER BY status").param("s", subject)
                .query(rs -> { byStatus.put(rs.getString(1), rs.getLong(2)); });
        long total = byStatus.values().stream().mapToLong(Long::longValue).sum();
        if (total == 0 && name == null && block == null) {
            throw new ApiException(HttpStatus.NOT_FOUND, "client_not_found", "No such client");
        }
        var span = db.sql("SELECT min(created_at), max(created_at) FROM booking_request WHERE consumer_subject = :s").param("s", subject)
                .query((rs, i) -> new String[] {iso(rs, 1), iso(rs, 2)}).single();
        var reviews = db.sql("SELECT count(*), count(*) FILTER (WHERE published), round(avg(rating)::numeric, 2) FROM review WHERE consumer_subject = :s")
                .param("s", subject).query((rs, i) -> new ReviewStats(rs.getLong(1), rs.getLong(2),
                        rs.getBigDecimal(3) == null ? null : rs.getBigDecimal(3).doubleValue())).single();
        var disputes = db.sql("SELECT count(*), count(*) FILTER (WHERE status = 'open') FROM dispute WHERE consumer_subject = :s")
                .param("s", subject).query((rs, i) -> new DisputeStats(rs.getLong(1), rs.getLong(2))).single();
        record(actor, "client.viewed", subject);
        return new ClientOverview(subject, name, new OrderStats(total, byStatus, span[0], span[1]), reviews, disputes, block);
    }

    @Transactional
    public ClientOrderPage orders(Jwt actor, String subject, int limit, int offset) {
        requireKnown(subject);
        long total = db.sql("SELECT count(*) FROM booking_request WHERE consumer_subject = :s").param("s", subject).query(Long.class).single();
        var items = db.sql("""
                SELECT b.id, b.order_number, b.status, o.title, p.name, b.slot_start, b.created_at, b.price_type, b.price_from, b.currency
                FROM booking_request b JOIN service_offer o ON o.id = b.offer_id JOIN partner p ON p.id = b.partner_id
                WHERE b.consumer_subject = :s ORDER BY b.created_at DESC, b.id LIMIT :n OFFSET :o""")
                .param("s", subject).param("n", limit).param("o", offset)
                .query((rs, i) -> new ClientOrder(rs.getString(1), rs.getString(2), rs.getString(3), rs.getString(4), rs.getString(5),
                        iso(rs, 6), iso(rs, 7), rs.getString(8), rs.getObject(9, Integer.class), rs.getString(10))).list();
        record(actor, "client.orders_viewed", subject);
        return new ClientOrderPage(total, items);
    }

    @Transactional
    public ClientAddressPage addresses(Jwt actor, String subject, int limit, int offset) {
        requireKnown(subject);
        String groups = """
                FROM booking_request WHERE consumer_subject = :s
                GROUP BY lower(btrim(street)), lower(btrim(apartment)), coalesce(entrance, ''), coalesce(floor, '')""";
        long total = db.sql("SELECT count(*) FROM (SELECT 1 " + groups + ") g").param("s", subject).query(Long.class).single();
        var items = db.sql("SELECT (array_agg(street ORDER BY created_at DESC))[1], (array_agg(apartment ORDER BY created_at DESC))[1], "
                        + "nullif(coalesce(entrance, ''), ''), nullif(coalesce(floor, ''), ''), count(*), max(created_at) " + groups
                        + " ORDER BY max(created_at) DESC, 1 LIMIT :n OFFSET :o")
                .param("s", subject).param("n", limit).param("o", offset)
                .query((rs, i) -> new ClientAddress(rs.getString(1), rs.getString(2), rs.getString(3), rs.getString(4), rs.getLong(5), iso(rs, 6))).list();
        record(actor, "client.addresses_viewed", subject);
        return new ClientAddressPage(total, items);
    }

    @Transactional
    public ClientFeedbackPage feedback(Jwt actor, String subject, String kind, int limit, int offset) {
        requireKnown(subject);
        ClientFeedbackPage page;
        if ("disputes".equals(kind)) {
            long total = db.sql("SELECT count(*) FROM dispute WHERE consumer_subject = :s").param("s", subject).query(Long.class).single();
            var items = db.sql("""
                    SELECT d.id, b.order_number, d.reason, d.status, d.created_at, d.resolved_at FROM dispute d JOIN booking_request b ON b.id = d.booking_id
                    WHERE d.consumer_subject = :s ORDER BY d.created_at DESC, d.id LIMIT :n OFFSET :o""")
                    .param("s", subject).param("n", limit).param("o", offset)
                    .query((rs, i) -> new ClientDispute(rs.getString(1), rs.getString(2), rs.getString(3), rs.getString(4), iso(rs, 5), iso(rs, 6))).list();
            page = new ClientFeedbackPage(kind, total, java.util.List.of(), items);
        } else {
            long total = db.sql("SELECT count(*) FROM review WHERE consumer_subject = :s").param("s", subject).query(Long.class).single();
            var items = db.sql("""
                    SELECT r.id, b.order_number, r.rating, r.comment, r.published, r.created_at FROM review r JOIN booking_request b ON b.id = r.booking_id
                    WHERE r.consumer_subject = :s ORDER BY r.created_at DESC, r.id LIMIT :n OFFSET :o""")
                    .param("s", subject).param("n", limit).param("o", offset)
                    .query((rs, i) -> new ClientReview(rs.getString(1), rs.getString(2), rs.getInt(3), rs.getString(4), rs.getBoolean(5), iso(rs, 6))).list();
            page = new ClientFeedbackPage("reviews", total, items, java.util.List.of());
        }
        record(actor, "client.feedback_viewed", subject);
        return page;
    }

    static final int EXPORT_MAX = 20_000;

    public record Export(java.util.List<String> header, java.util.List<java.util.List<Object>> rows, boolean truncated) {}

    /**
     * Customers who placed orders (ref 130) as CSV: the same population as the list, with the block flag. Only what the service
     * owns: no phone, e-mail or registration date. The export is audited.
     */
    @Transactional
    public Export export(Jwt actor) {
        java.util.List<java.util.List<Object>> rows = db.sql("""
                SELECT c.subject, u.display_name, c.orders, c.first_at, c.last_at, (k.subject IS NOT NULL)
                FROM (SELECT consumer_subject AS subject, count(*) AS orders, min(created_at) AS first_at, max(created_at) AS last_at
                      FROM booking_request GROUP BY consumer_subject) c
                LEFT JOIN user_profile u ON u.subject = c.subject LEFT JOIN control_client_block k ON k.subject = c.subject
                ORDER BY c.last_at DESC, c.subject LIMIT :n""").param("n", EXPORT_MAX + 1).query((rs, i) -> {
                    java.util.List<Object> row = new java.util.ArrayList<>();
                    row.add(rs.getString(1));
                    row.add(rs.getString(2));
                    row.add(rs.getLong(3));
                    row.add(iso(rs, 4));
                    row.add(iso(rs, 5));
                    row.add(rs.getBoolean(6));
                    return row;
                }).list();
        record(actor, "client.exported", "all");
        boolean truncated = rows.size() > EXPORT_MAX;
        return new Export(java.util.List.of("client_id", "name", "orders", "first_order_at", "last_order_at", "blocked"),
                truncated ? rows.subList(0, EXPORT_MAX) : rows, truncated);
    }

    public BlockedPage blocked(int limit, int offset) {
        long total = db.sql("SELECT count(*) FROM control_client_block").query(Long.class).single();
        var items = db.sql("""
                SELECT k.subject, p.display_name, k.reason, k.blocked_at, k.blocked_by FROM control_client_block k
                LEFT JOIN user_profile p ON p.subject = k.subject ORDER BY k.blocked_at DESC, k.subject LIMIT :n OFFSET :o""")
                .param("n", limit).param("o", offset)
                .query((rs, i) -> new BlockedClient(rs.getString(1), rs.getString(2), rs.getString(3), iso(rs, 4), rs.getString(5))).list();
        return new BlockedPage(total, items);
    }

    private void requireKnown(String subject) {
        boolean known = db.sql("""
                SELECT EXISTS (SELECT 1 FROM booking_request WHERE consumer_subject = :s) OR EXISTS (SELECT 1 FROM user_profile WHERE subject = :s)
                    OR EXISTS (SELECT 1 FROM control_client_block WHERE subject = :s)""").param("s", subject).query(Boolean.class).single();
        if (!known) throw new ApiException(HttpStatus.NOT_FOUND, "client_not_found", "No such client");
    }

    private void record(Jwt actor, String action, String subject) {
        OperatorRole role = operators.roleOf(actor.getSubject())
                .orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN, "forbidden", "Access denied"));
        audit.record(actor, role, action, "client", subject, null, null, null);
    }

    public static String iso(ResultSet rs, int column) throws SQLException {
        OffsetDateTime t = rs.getObject(column, OffsetDateTime.class);
        return t == null ? null : t.toInstant().toString();
    }
}
