package com.zangar.homeservices.orders.infrastructure;

import com.zangar.homeservices.orders.application.ControlOrderDtos.*;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** The paged order list of Control. {@code group} is one of the fixed keys of {@link #GROUPS}. */
@Repository
public class ControlOrderListRepository {
    private static final String OPEN_DISPUTE = "EXISTS (SELECT 1 FROM dispute d WHERE d.booking_id = b.id AND d.status = 'open')";
    private static final String OVERDUE = "(b.status IN ('pending','confirmed','assigned','accepted','en_route') "
            + "AND b.slot_start < current_timestamp - interval '2 hours')";
    private static final String JOINS = " JOIN service_offer o ON o.id = b.offer_id JOIN partner p ON p.id = b.partner_id "
            + "LEFT JOIN specialist sp ON sp.id = b.specialist_id LEFT JOIN user_profile up ON up.subject = b.consumer_subject";
    private static final String FROM = " FROM booking_request b" + JOINS;
    private static final String NEWEST_FIRST = " ORDER BY b.created_at DESC, b.id";
    /**
     * Status groups behind the monitoring tabs. new, assigned, in_work, completed and cancelled cover every status once;
     * scheduled is the «Запланированы» tab of the Figma frame 127:246210: every order not started yet (new + assigned).
     */
    private static final Map<String, String> GROUPS = Map.of(
            "new", "b.status IN ('pending','confirmed')",
            "scheduled", "b.status IN ('pending','confirmed','assigned','accepted')",
            "assigned", "b.status IN ('assigned','accepted')",
            "in_work", "b.status IN ('en_route','arrived','in_progress')",
            "completed", "b.status = 'completed'",
            "cancelled", "b.status IN ('declined','cancelled')");
    /** For aggregates over all orders: the open disputes are read once, not once per order. */
    private static final String HAS_OPEN_DISPUTE = "b.id IN (SELECT d.booking_id FROM dispute d WHERE d.status = 'open')";
    private static final String DAY_START = "(date_trunc('day', current_timestamp AT TIME ZONE 'Asia/Almaty') AT TIME ZONE 'Asia/Almaty')";
    /**
     * The order reached its current state on the current Asia/Almaty day (by its history event). Read once for all
     * orders; the {@code created_at} range uses its index and prunes partitions.
     */
    private static final String TODAY = "(b.id, b.status) IN (SELECT e.booking_id, e.to_status FROM booking_event e WHERE e.created_at >= "
            + DAY_START + " AND e.created_at < " + DAY_START + " + interval '1 day')";
    private static final String RATING = "SELECT round(avg(r.rating), 1) AS rating, count(*) AS n FROM booking_request rb "
            + "JOIN review r ON r.booking_id = rb.id AND r.published WHERE rb.specialist_id = b.specialist_id";
    private static final String SCOPE = " WHERE (CAST(:city AS text) IS NULL OR o.city = :city)"
            + " AND (CAST(:offer AS uuid) IS NULL OR b.offer_id = :offer) AND (CAST(:spec AS uuid) IS NULL OR b.specialist_id = :spec)"
            + " AND (CAST(:from AS timestamptz) IS NULL OR b.created_at >= :from) AND (CAST(:to AS timestamptz) IS NULL OR b.created_at < :to)"
            + " AND (:q = '' OR strpos(lower(concat_ws(' ', b.order_number, o.title, b.street, b.apartment, sp.name, up.display_name, p.name)), lower(:q)) > 0)";
    private static final String WHERE = SCOPE + " AND (CAST(:st AS text) IS NULL OR b.status = :st)"
            + " AND (CAST(:prob AS boolean) IS NULL OR (" + OPEN_DISPUTE + " OR " + OVERDUE + ") = :prob)";

    private final JdbcClient jdbc;

    ControlOrderListRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public static boolean isGroup(String group) {
        return GROUPS.containsKey(group);
    }

    private static String where(String group) {
        return group == null || group.isEmpty() ? WHERE : WHERE + " AND " + GROUPS.get(group);
    }

    public List<OrderRow> items(String group, String st, String c, UUID offerId, UUID specialistId, OffsetDateTime from, OffsetDateTime to, Boolean problem, String text, int page, int size) {
        // The ids of the page come first, so the rating and the flags are computed for the shown rows only.
        String ids = "SELECT b.id" + FROM + where(group) + NEWEST_FIRST + " LIMIT :limit OFFSET :offset";
        return jdbc.sql("WITH page AS (" + ids + ") SELECT b.id, b.order_number, b.status, o.title, o.id, o.city, o.category_id, p.name, "
                        + "b.specialist_id, sp.name, up.display_name, b.consumer_subject, b.slot_start, b.created_at, b.street, b.apartment, "
                        + "b.latitude, b.longitude, b.price_from, b.currency, " + OPEN_DISPUTE + ", " + OVERDUE + ", rt.rating, coalesce(rt.n, 0)"
                        + " FROM page JOIN booking_request b ON b.id = page.id" + JOINS
                        + " LEFT JOIN LATERAL (" + RATING + ") rt ON true" + NEWEST_FIRST)
                .param("st", st).param("city", c).param("offer", offerId).param("spec", specialistId).param("from", from).param("to", to)
                .param("prob", problem).param("q", text).param("limit", size).param("offset", (page - 1) * size)
                .query((rs, n) -> {
                    boolean dispute = rs.getBoolean(21);
                    boolean overdue = rs.getBoolean(22);
                    return new OrderRow(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getString(4), rs.getObject(5, UUID.class),
                            rs.getString(6), rs.getObject(7, UUID.class), rs.getString(8), rs.getObject(9, UUID.class), rs.getString(10),
                            rs.getString(11), rs.getString(12), rs.getObject(13, OffsetDateTime.class), rs.getObject(14, OffsetDateTime.class),
                            rs.getString(15), rs.getString(16), rs.getObject(17, Double.class), rs.getObject(18, Double.class),
                            rs.getObject(19, Integer.class), rs.getString(20), dispute || overdue, dispute ? "dispute" : overdue ? "overdue" : null,
                            rs.getObject(23) == null ? null : rs.getDouble(23), rs.getLong(24));
                }).list();
    }

    /** Matching orders and how many of them have a problem. */
    public long[] counts(String group, String st, String c, UUID offerId, UUID specialistId, OffsetDateTime from, OffsetDateTime to, Boolean problem, String text) {
        String where = where(group);
        return jdbc.sql("SELECT count(*), count(*) FILTER (WHERE " + HAS_OPEN_DISPUTE + " OR " + OVERDUE + ")" + FROM + where)
                .param("st", st).param("city", c).param("offer", offerId).param("spec", specialistId).param("from", from).param("to", to)
                .param("prob", problem).param("q", text).query((rs, n) -> new long[]{rs.getLong(1), rs.getLong(2)}).single();
    }

    public OrderSummary summary(String city, UUID offerId, UUID specialistId, OffsetDateTime from, OffsetDateTime to, String q) {
        StringBuilder sql = new StringBuilder("SELECT count(*)");
        for (String key : new String[]{"new", "assigned", "in_work", "completed", "cancelled"}) {
            sql.append(", count(*) FILTER (WHERE ").append(GROUPS.get(key)).append(')');
        }
        sql.append(", count(*) FILTER (WHERE ").append(HAS_OPEN_DISPUTE).append(" OR ").append(OVERDUE).append(')')
                .append(", count(*) FILTER (WHERE ").append(GROUPS.get("completed")).append(" AND ").append(TODAY).append(')')
                .append(", count(*) FILTER (WHERE ").append(GROUPS.get("cancelled")).append(" AND ").append(TODAY).append(')')
                .append(", count(*) FILTER (WHERE ").append(GROUPS.get("scheduled")).append(')')
                .append(FROM).append(SCOPE);
        return jdbc.sql(sql.toString()).param("city", city).param("offer", offerId).param("spec", specialistId)
                .param("from", from).param("to", to).param("q", q)
                .query((rs, n) -> new OrderSummary(rs.getLong(1), rs.getLong(2), rs.getLong(3), rs.getLong(4), rs.getLong(5),
                        rs.getLong(6), rs.getLong(7), rs.getLong(8), rs.getLong(9), rs.getLong(10))).single();
    }

    public Optional<OrderDetails> details(UUID id) {
        return jdbc.sql("SELECT b.id, b.note, up.display_name, b.consumer_subject, b.specialist_id, rt.rating, coalesce(rt.n, 0)"
                        + " FROM booking_request b LEFT JOIN user_profile up ON up.subject = b.consumer_subject"
                        + " LEFT JOIN LATERAL (" + RATING + ") rt ON true WHERE b.id = :id")
                .param("id", id)
                .query((rs, n) -> new OrderDetails(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getString(4),
                        rs.getObject(5, UUID.class), rs.getObject(6) == null ? null : rs.getDouble(6), rs.getLong(7)))
                .optional();
    }
}
