package com.zangar.homeservices.control;

import com.zangar.homeservices.control.ControlOrderDtos.*;
import java.time.OffsetDateTime;
import java.util.Set;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Paged, filterable order list for Control. Read-only; the existing unpaged endpoint stays for its current consumers. */
@Service
class ControlOrderListService {
    private static final Set<String> STATUSES = Set.of("pending", "confirmed", "declined", "cancelled", "assigned", "accepted",
            "en_route", "arrived", "in_progress", "completed");
    private static final String OPEN_DISPUTE = "EXISTS (SELECT 1 FROM dispute d WHERE d.booking_id = b.id AND d.status = 'open')";
    private static final String OVERDUE = "(b.status IN ('pending','confirmed','assigned','accepted','en_route') "
            + "AND b.slot_start < current_timestamp - interval '2 hours')";
    private static final String FROM = " FROM booking_request b JOIN service_offer o ON o.id = b.offer_id JOIN partner p ON p.id = b.partner_id "
            + "LEFT JOIN specialist sp ON sp.id = b.specialist_id LEFT JOIN user_profile up ON up.subject = b.consumer_subject";
    private static final String WHERE = " WHERE (CAST(:st AS text) IS NULL OR b.status = :st) AND (CAST(:city AS text) IS NULL OR o.city = :city)"
            + " AND (CAST(:offer AS uuid) IS NULL OR b.offer_id = :offer) AND (CAST(:spec AS uuid) IS NULL OR b.specialist_id = :spec)"
            + " AND (CAST(:from AS timestamptz) IS NULL OR b.created_at >= :from) AND (CAST(:to AS timestamptz) IS NULL OR b.created_at < :to)"
            + " AND (CAST(:prob AS boolean) IS NULL OR (" + OPEN_DISPUTE + " OR " + OVERDUE + ") = :prob)"
            + " AND (:q = '' OR strpos(lower(concat_ws(' ', b.order_number, o.title, b.street, b.apartment, sp.name, up.display_name, p.name)), lower(:q)) > 0)";

    private final JdbcClient jdbc;

    ControlOrderListService(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    @Transactional(readOnly = true)
    OrderPage list(String status, String city, UUID offerId, UUID specialistId, OffsetDateTime from, OffsetDateTime to, Boolean problem,
                   String q, int page, int size) {
        if (page < 1 || page > 5000 || size < 1 || size > 100 || (status != null && !status.isEmpty() && !STATUSES.contains(status))
                || (from != null && to != null && !to.isAfter(from))) {
            throw ControlQuery.invalid("Invalid order list parameters");
        }
        String st = ControlQuery.blankToNull(status);
        String text = ControlQuery.text(q);
        String c = ControlQuery.blankToNull(city);
        var items = jdbc.sql("SELECT b.id, b.order_number, b.status, o.title, o.id, o.city, o.category_id, p.name, b.specialist_id, sp.name, "
                        + "up.display_name, b.consumer_subject, b.slot_start, b.created_at, b.street, b.apartment, b.latitude, b.longitude, "
                        + "b.price_from, b.currency, " + OPEN_DISPUTE + ", " + OVERDUE + FROM + WHERE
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
                            rs.getObject(19, Integer.class), rs.getString(20), dispute || overdue, dispute ? "dispute" : overdue ? "overdue" : null);
                }).list();
        long[] counts = jdbc.sql("SELECT count(*), count(*) FILTER (WHERE " + OPEN_DISPUTE + " OR " + OVERDUE + ")" + FROM + WHERE)
                .param("st", st).param("city", c).param("offer", offerId).param("spec", specialistId).param("from", from).param("to", to)
                .param("prob", problem).param("q", text).query((rs, n) -> new long[]{rs.getLong(1), rs.getLong(2)}).single();
        return new OrderPage(page, size, counts[0], counts[1], items);
    }
}
