package com.zangar.homeservices.clients.infrastructure;

import com.zangar.homeservices.clients.application.ClientDtos.Block;
import com.zangar.homeservices.clients.application.ClientDtos.BlockedClient;
import com.zangar.homeservices.clients.application.ClientDtos.ClientAddress;
import com.zangar.homeservices.clients.application.ClientDtos.ClientDispute;
import com.zangar.homeservices.clients.application.ClientDtos.ClientOrder;
import com.zangar.homeservices.clients.application.ClientDtos.ClientReview;
import com.zangar.homeservices.clients.application.ClientDtos.DisputeStats;
import com.zangar.homeservices.clients.application.ClientDtos.ReviewStats;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Reads of one client's orders, addresses, feedback and block, plus the directory lists. */
@Repository
public class ClientDirectoryRepository {
    private final JdbcClient db;

    ClientDirectoryRepository(JdbcClient db) {
        this.db = db;
    }

    public Optional<String> displayName(String subject) {
        return db.sql("SELECT display_name FROM user_profile WHERE subject = :s").param("s", subject).query(String.class).optional();
    }

    public Optional<Block> block(String subject) {
        return db.sql("SELECT reason, blocked_at, blocked_by FROM control_client_block WHERE subject = :s").param("s", subject)
                .query((rs, i) -> new Block(rs.getString(1), ClientRows.iso(rs, 2), rs.getString(3))).optional();
    }

    public Map<String, Long> ordersByStatus(String subject) {
        Map<String, Long> byStatus = new LinkedHashMap<>();
        db.sql("SELECT status, count(*) FROM booking_request WHERE consumer_subject = :s GROUP BY status ORDER BY status").param("s", subject)
                .query(rs -> { byStatus.put(rs.getString(1), rs.getLong(2)); });
        return byStatus;
    }

    /** First and last order time; both null without orders. */
    public String[] orderSpan(String subject) {
        return db.sql("SELECT min(created_at), max(created_at) FROM booking_request WHERE consumer_subject = :s").param("s", subject)
                .query((rs, i) -> new String[] {ClientRows.iso(rs, 1), ClientRows.iso(rs, 2)}).single();
    }

    public ReviewStats reviewStats(String subject) {
        return db.sql("SELECT count(*), count(*) FILTER (WHERE published), round(avg(rating)::numeric, 2) FROM review WHERE consumer_subject = :s")
                .param("s", subject).query((rs, i) -> new ReviewStats(rs.getLong(1), rs.getLong(2),
                        rs.getBigDecimal(3) == null ? null : rs.getBigDecimal(3).doubleValue())).single();
    }

    public DisputeStats disputeStats(String subject) {
        return db.sql("SELECT count(*), count(*) FILTER (WHERE status = 'open') FROM dispute WHERE consumer_subject = :s AND opened_by = 'consumer'")
                .param("s", subject).query((rs, i) -> new DisputeStats(rs.getLong(1), rs.getLong(2))).single();
    }

    public long countOrders(String subject) {
        return db.sql("SELECT count(*) FROM booking_request WHERE consumer_subject = :s").param("s", subject).query(Long.class).single();
    }

    public List<ClientOrder> orders(String subject, int limit, int offset) {
        return db.sql("""
                SELECT b.id, b.order_number, b.status, o.title, p.name, b.slot_start, b.created_at, b.price_type, b.price_from, b.currency,
                       (SELECT c.slug FROM city c WHERE c.id = b.city_id)
                FROM booking_request b JOIN service_offer o ON o.id = b.offer_id JOIN partner p ON p.id = b.partner_id
                WHERE b.consumer_subject = :s ORDER BY b.created_at DESC, b.id LIMIT :n OFFSET :o""")
                .param("s", subject).param("n", limit).param("o", offset)
                .query((rs, i) -> new ClientOrder(rs.getString(1), rs.getString(2), rs.getString(3), rs.getString(4), rs.getString(5),
                        ClientRows.iso(rs, 6), ClientRows.iso(rs, 7), rs.getString(8), rs.getObject(9, Integer.class), rs.getString(10), rs.getString(11))).list();
    }

    private static final String ADDRESS_GROUPS = """
                FROM booking_request WHERE consumer_subject = :s
                GROUP BY lower(btrim(street)), lower(btrim(apartment)), coalesce(entrance, ''), coalesce(floor, '')""";

    public long countAddresses(String subject) {
        return db.sql("SELECT count(*) FROM (SELECT 1 " + ADDRESS_GROUPS + ") g").param("s", subject).query(Long.class).single();
    }

    public List<ClientAddress> addresses(String subject, int limit, int offset) {
        return db.sql("SELECT (array_agg(street ORDER BY created_at DESC))[1], (array_agg(apartment ORDER BY created_at DESC))[1], "
                        + "nullif(coalesce(entrance, ''), ''), nullif(coalesce(floor, ''), ''), count(*), max(created_at) " + ADDRESS_GROUPS
                        + " ORDER BY max(created_at) DESC, 1 LIMIT :n OFFSET :o")
                .param("s", subject).param("n", limit).param("o", offset)
                .query((rs, i) -> new ClientAddress(rs.getString(1), rs.getString(2), rs.getString(3), rs.getString(4), rs.getLong(5), ClientRows.iso(rs, 6))).list();
    }

    public long countDisputes(String subject) {
        return db.sql("SELECT count(*) FROM dispute WHERE consumer_subject = :s AND opened_by = 'consumer'").param("s", subject).query(Long.class).single();
    }

    public List<ClientDispute> disputes(String subject, int limit, int offset) {
        return db.sql("""
                SELECT d.id, b.order_number, d.reason, d.status, d.created_at, d.resolved_at FROM dispute d JOIN booking_request b ON b.id = d.booking_id
                WHERE d.consumer_subject = :s ORDER BY d.created_at DESC, d.id LIMIT :n OFFSET :o""")
                .param("s", subject).param("n", limit).param("o", offset)
                .query((rs, i) -> new ClientDispute(rs.getString(1), rs.getString(2), rs.getString(3), rs.getString(4), ClientRows.iso(rs, 5), ClientRows.iso(rs, 6))).list();
    }

    public long countReviews(String subject) {
        return db.sql("SELECT count(*) FROM review WHERE consumer_subject = :s").param("s", subject).query(Long.class).single();
    }

    public List<ClientReview> reviews(String subject, int limit, int offset) {
        return db.sql("""
                SELECT r.id, b.order_number, r.rating, r.comment, r.published, r.created_at, p.name
                FROM review r JOIN booking_request b ON b.id = r.booking_id JOIN partner p ON p.id = b.partner_id
                WHERE r.consumer_subject = :s ORDER BY r.created_at DESC, r.id LIMIT :n OFFSET :o""")
                .param("s", subject).param("n", limit).param("o", offset)
                .query((rs, i) -> new ClientReview(rs.getString(1), rs.getString(2), rs.getInt(3), rs.getString(4), rs.getBoolean(5), ClientRows.iso(rs, 6), rs.getString(7))).list();
    }

    public List<List<Object>> exportRows(int limit) {
        return db.sql("""
                SELECT c.subject, u.display_name, c.orders, c.first_at, c.last_at, (k.subject IS NOT NULL)
                FROM (SELECT consumer_subject AS subject, count(*) AS orders, min(created_at) AS first_at, max(created_at) AS last_at
                      FROM booking_request GROUP BY consumer_subject) c
                LEFT JOIN user_profile u ON u.subject = c.subject LEFT JOIN control_client_block k ON k.subject = c.subject
                ORDER BY c.last_at DESC, c.subject LIMIT :n""").param("n", limit).query((rs, i) -> {
                    List<Object> row = new ArrayList<>();
                    row.add(rs.getString(1));
                    row.add(rs.getString(2));
                    row.add(rs.getLong(3));
                    row.add(ClientRows.iso(rs, 4));
                    row.add(ClientRows.iso(rs, 5));
                    row.add(rs.getBoolean(6));
                    return row;
                }).list();
    }

    public long countBlocked() {
        return db.sql("SELECT count(*) FROM control_client_block").query(Long.class).single();
    }

    public List<BlockedClient> blocked(int limit, int offset) {
        return db.sql("""
                SELECT k.subject, p.display_name, k.reason, k.blocked_at, k.blocked_by FROM control_client_block k
                LEFT JOIN user_profile p ON p.subject = k.subject ORDER BY k.blocked_at DESC, k.subject LIMIT :n OFFSET :o""")
                .param("n", limit).param("o", offset)
                .query((rs, i) -> new BlockedClient(rs.getString(1), rs.getString(2), rs.getString(3), ClientRows.iso(rs, 4), rs.getString(5))).list();
    }

    /** Anything this service holds under the subject: orders, a profile or a block. */
    public boolean known(String subject) {
        return db.sql("""
                SELECT EXISTS (SELECT 1 FROM booking_request WHERE consumer_subject = :s) OR EXISTS (SELECT 1 FROM user_profile WHERE subject = :s)
                    OR EXISTS (SELECT 1 FROM control_client_block WHERE subject = :s)""").param("s", subject).query(Boolean.class).single();
    }
}
