package com.zangar.homeservices.orders.application;

import com.zangar.homeservices.orders.application.ControlOrderDtos.*;
import com.zangar.homeservices.web.ApiException;
import com.zangar.homeservices.web.ControlAudit;
import com.zangar.homeservices.web.ControlQuery;
import java.time.OffsetDateTime;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Paged, filterable order list for Control. Read-only; the existing unpaged endpoint stays for its current consumers. */
@Service
public class ControlOrderListService {
    private static final Set<String> STATUSES = Set.of("pending", "confirmed", "declined", "cancelled", "assigned", "accepted",
            "en_route", "arrived", "in_progress", "completed");
    private static final String OPEN_DISPUTE = "EXISTS (SELECT 1 FROM dispute d WHERE d.booking_id = b.id AND d.status = 'open')";
    private static final String OVERDUE = "(b.status IN ('pending','confirmed','assigned','accepted','en_route') "
            + "AND b.slot_start < current_timestamp - interval '2 hours')";
    private static final String FROM = " FROM booking_request b JOIN service_offer o ON o.id = b.offer_id JOIN partner p ON p.id = b.partner_id "
            + "LEFT JOIN specialist sp ON sp.id = b.specialist_id LEFT JOIN user_profile up ON up.subject = b.consumer_subject";
    /** Status groups behind the monitoring tabs; together they cover every status once. */
    private static final Map<String, String> GROUPS = Map.of(
            "new", "b.status IN ('pending','confirmed')",
            "assigned", "b.status IN ('assigned','accepted')",
            "in_work", "b.status IN ('en_route','arrived','in_progress')",
            "completed", "b.status = 'completed'",
            "cancelled", "b.status IN ('declined','cancelled')");
    /** The order reached the given final state on the current Asia/Almaty day (by its history event). */
    private static final String TODAY = "EXISTS (SELECT 1 FROM booking_event e WHERE e.booking_id = b.id AND e.to_status = b.status "
            + "AND (e.created_at AT TIME ZONE 'Asia/Almaty')::date = (current_timestamp AT TIME ZONE 'Asia/Almaty')::date)";
    private static final String RATING = "SELECT round(avg(r.rating), 1) AS rating, count(*) AS n FROM booking_request rb "
            + "JOIN review r ON r.booking_id = rb.id AND r.published WHERE rb.specialist_id = b.specialist_id";
    private static final String SCOPE = " WHERE (CAST(:city AS text) IS NULL OR o.city = :city)"
            + " AND (CAST(:offer AS uuid) IS NULL OR b.offer_id = :offer) AND (CAST(:spec AS uuid) IS NULL OR b.specialist_id = :spec)"
            + " AND (CAST(:from AS timestamptz) IS NULL OR b.created_at >= :from) AND (CAST(:to AS timestamptz) IS NULL OR b.created_at < :to)"
            + " AND (:q = '' OR strpos(lower(concat_ws(' ', b.order_number, o.title, b.street, b.apartment, sp.name, up.display_name, p.name)), lower(:q)) > 0)";
    private static final String WHERE = SCOPE + " AND (CAST(:st AS text) IS NULL OR b.status = :st)"
            + " AND (CAST(:prob AS boolean) IS NULL OR (" + OPEN_DISPUTE + " OR " + OVERDUE + ") = :prob)";

    private final JdbcClient jdbc;

    public ControlOrderListService(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    @Transactional(readOnly = true)
    public OrderPage list(String status, String city, UUID offerId, UUID specialistId, OffsetDateTime from, OffsetDateTime to, Boolean problem,
                   String q, int page, int size, String group) {
        if (page < 1 || page > 5000 || size < 1 || size > 100 || (status != null && !status.isEmpty() && !STATUSES.contains(status))
                || (from != null && to != null && !to.isAfter(from)) || (group != null && !group.isEmpty() && !GROUPS.containsKey(group))) {
            throw ControlQuery.invalid("Invalid order list parameters");
        }
        String st = ControlQuery.blankToNull(status);
        String text = ControlQuery.text(q);
        String c = ControlQuery.blankToNull(city);
        String where = group == null || group.isEmpty() ? WHERE : WHERE + " AND " + GROUPS.get(group);
        var items = jdbc.sql("SELECT b.id, b.order_number, b.status, o.title, o.id, o.city, o.category_id, p.name, b.specialist_id, sp.name, "
                        + "up.display_name, b.consumer_subject, b.slot_start, b.created_at, b.street, b.apartment, b.latitude, b.longitude, "
                        + "b.price_from, b.currency, " + OPEN_DISPUTE + ", " + OVERDUE + ", rt.rating, coalesce(rt.n, 0)" + FROM
                        + " LEFT JOIN LATERAL (" + RATING + ") rt ON true" + where
                        + " ORDER BY b.created_at DESC, b.id LIMIT :limit OFFSET :offset")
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
        long[] counts = jdbc.sql("SELECT count(*), count(*) FILTER (WHERE " + OPEN_DISPUTE + " OR " + OVERDUE + ")" + FROM + where)
                .param("st", st).param("city", c).param("offer", offerId).param("spec", specialistId).param("from", from).param("to", to)
                .param("prob", problem).param("q", text).query((rs, n) -> new long[]{rs.getLong(1), rs.getLong(2)}).single();
        return new OrderPage(page, size, counts[0], counts[1], summary(c, offerId, specialistId, from, to, text), items);
    }

    private OrderSummary summary(String city, UUID offerId, UUID specialistId, OffsetDateTime from, OffsetDateTime to, String q) {
        StringBuilder sql = new StringBuilder("SELECT count(*)");
        for (String key : new String[]{"new", "assigned", "in_work", "completed", "cancelled"}) {
            sql.append(", count(*) FILTER (WHERE ").append(GROUPS.get(key)).append(')');
        }
        sql.append(", count(*) FILTER (WHERE ").append(OPEN_DISPUTE).append(" OR ").append(OVERDUE).append(')')
                .append(", count(*) FILTER (WHERE ").append(GROUPS.get("completed")).append(" AND ").append(TODAY).append(')')
                .append(", count(*) FILTER (WHERE ").append(GROUPS.get("cancelled")).append(" AND ").append(TODAY).append(')')
                .append(FROM).append(SCOPE);
        return jdbc.sql(sql.toString()).param("city", city).param("offer", offerId).param("spec", specialistId)
                .param("from", from).param("to", to).param("q", q)
                .query((rs, n) -> new OrderSummary(rs.getLong(1), rs.getLong(2), rs.getLong(3), rs.getLong(4), rs.getLong(5),
                        rs.getLong(6), rs.getLong(7), rs.getLong(8), rs.getLong(9))).single();
    }

    @Transactional
    public OrderDetails details(Jwt actor, UUID id) {
        OrderDetails found = jdbc.sql("SELECT b.id, b.note, up.display_name, b.consumer_subject, b.specialist_id, rt.rating, coalesce(rt.n, 0)"
                        + " FROM booking_request b LEFT JOIN user_profile up ON up.subject = b.consumer_subject"
                        + " LEFT JOIN LATERAL (" + RATING + ") rt ON true WHERE b.id = :id")
                .param("id", id)
                .query((rs, n) -> new OrderDetails(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getString(4),
                        rs.getObject(5, UUID.class), rs.getObject(6) == null ? null : rs.getDouble(6), rs.getLong(7)))
                .optional().orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "order_not_found", "Order not found"));
        ControlAudit.record(jdbc, actor, "order_details_read", id);
        return found;
    }
}
