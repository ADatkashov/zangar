package com.zangar.homeservices.booking.infrastructure;

import com.zangar.homeservices.booking.application.Dtos.*;
import com.zangar.homeservices.booking.application.InsightsDtos.*;
import com.zangar.homeservices.catalog.application.CatalogDtos.*;
import com.zangar.homeservices.orders.application.OrderQueryDtos.*;
import com.zangar.homeservices.partners.application.PartnerDtos.*;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Read-only back-office (Control) queries: catalog, companies, customers, order history, audit and dashboards. Writes stay in the owning repositories. */
@Repository
public class ControlQueries {
    private final JdbcClient jdbc;

    public ControlQueries(JdbcClient jdbc) { this.jdbc = jdbc; }

    /** Control's catalog: every offer with its partner, including inactive ones. */
    public List<ControlServiceView> controlServices() {
        return jdbc.sql("SELECT o.id, o.title, p.name, o.city, o.price_from, o.active, o.category_id, o.featured, o.created_at "
                        + "FROM service_offer o JOIN partner p ON p.id = o.partner_id ORDER BY o.featured DESC, o.active DESC, p.name, o.title, o.id LIMIT 500")
                .query((rs, n) -> new ControlServiceView(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getString(4),
                        rs.getInt(5), rs.getBoolean(6), rs.getObject(7, UUID.class), rs.getBoolean(8),
                        BookingRepository.iso(rs.getObject(9, OffsetDateTime.class)))).list();
    }

    /** Group by booking creation month, including only currently published ratings of completed bookings. */
    public PerformanceReport performance(UUID specialist, UUID partner, Instant instant) {
        var month = java.time.YearMonth.from(instant.atZone(BookingRepository.ZONE));
        String scope = specialist == null ? "b.partner_id" : "b.specialist_id";
        String sql = """
                WITH jobs AS (
                    SELECT date_trunc('month', b.created_at AT TIME ZONE 'Asia/Almaty')::date AS cohort,
                           b.status = 'completed' AS completed, b.status = 'cancelled' AS cancelled,
                           b.created_at BETWEEN :since AND :until AS recent, r.rating, r.punctual, r.quality, r.tidy
                    FROM booking_request b
                    LEFT JOIN review r ON r.booking_id = b.id AND r.published AND b.status = 'completed'
                    WHERE %s = :owner
                )
                SELECT cohort, count(*) AS orders, count(*) FILTER (WHERE completed) AS finished,
                       count(rating) AS reviews, round(avg(rating), 2) AS rating,
                       count(*) FILTER (WHERE rating = 1), count(*) FILTER (WHERE rating = 2),
                       count(*) FILTER (WHERE rating = 3), count(*) FILTER (WHERE rating = 4),
                       count(*) FILTER (WHERE rating = 5),
                       count(*) FILTER (WHERE recent) AS recent_orders,
                       count(*) FILTER (WHERE recent AND completed) AS recent_completed,
                       count(*) FILTER (WHERE recent AND cancelled) AS recent_cancelled,
                       count(*) FILTER (WHERE punctual) AS punctual,
                       count(*) FILTER (WHERE quality) AS quality,
                       count(*) FILTER (WHERE tidy) AS tidy
                FROM jobs GROUP BY GROUPING SETS ((), (cohort))
                HAVING grouping(cohort) = 1 OR cohort BETWEEN :first AND :last
                ORDER BY cohort NULLS FIRST
                """.formatted(scope);
        return jdbc.sql(sql).param("owner", specialist == null ? partner : specialist)
                .param("since", instant.minus(java.time.Duration.ofDays(30)).atZone(BookingRepository.ZONE).toOffsetDateTime())
                .param("until", instant.atZone(BookingRepository.ZONE).toOffsetDateTime())
                .param("first", month.minusMonths(5).atDay(1)).param("last", month.atDay(1))
                .query(rs -> {
                    rs.next();
                    long total = rs.getLong("orders"), completed = rs.getLong("finished"), reviews = rs.getLong("reviews");
                    BigDecimal rating = rs.getBigDecimal("rating");
                    long orders30 = rs.getLong("recent_orders"), completed30 = rs.getLong("recent_completed");
                    long cancelled30 = rs.getLong("recent_cancelled"), punctual = rs.getLong("punctual");
                    long quality = rs.getLong("quality"), tidy = rs.getLong("tidy");
                    var stars = List.of(rs.getLong(6), rs.getLong(7), rs.getLong(8), rs.getLong(9), rs.getLong(10));
                    var months = new java.util.ArrayList<PerformanceMonth>();
                    for (int i = 5; i >= 0; i--) months.add(new PerformanceMonth(month.minusMonths(i).toString(), 0, 0, null));
                    while (rs.next()) {
                        var cohort = java.time.YearMonth.from(rs.getObject("cohort", java.time.LocalDate.class));
                        int index = (int) java.time.temporal.ChronoUnit.MONTHS.between(month.minusMonths(5), cohort);
                        months.set(index, new PerformanceMonth(cohort.toString(), rs.getLong("finished"),
                                rs.getLong("reviews"), rs.getBigDecimal("rating")));
                    }
                    return new PerformanceReport(total, completed, reviews, rating, orders30, completed30,
                            cancelled30, punctual, quality, tidy, stars, months);
                });
    }

    /** One statement gives the dashboard a consistent snapshot without returning customer or order identifiers. */
    public DashboardSummary dashboard(Instant instant) {
        var now = instant.atZone(BookingRepository.ZONE);
        var start = now.toLocalDate().minusDays(59).atStartOfDay(BookingRepository.ZONE);
        return jdbc.sql("""
                WITH totals AS (
                    SELECT count(DISTINCT consumer_subject) AS clients,
                           count(*) FILTER (WHERE status NOT IN ('completed','declined','cancelled')
                               AND slot_start < :asOf) AS attention,
                           (SELECT count(*) FROM partner) AS partners
                    FROM booking_request
                ), recent AS (
                    SELECT status, created_at AT TIME ZONE 'Asia/Almaty' AS local_at
                    FROM booking_request WHERE created_at >= :start AND created_at <= :asOf
                ), grouped AS (
                    SELECT CAST(:today AS date) - local_at::date AS days_ago,
                           CASE WHEN local_at::date >= CAST(:today AS date) - 1
                                THEN extract(hour FROM local_at)::int ELSE 0 END AS hour_no,
                           status, count(*) AS orders
                    FROM recent GROUP BY 1, 2, 3
                )
                SELECT * FROM totals LEFT JOIN grouped ON true ORDER BY days_ago, hour_no, status
                """).param("asOf", now.toOffsetDateTime()).param("today", now.toLocalDate())
                .param("start", start.toOffsetDateTime()).query(rs -> {
                    rs.next();
                    long clients = rs.getLong("clients"), attention = rs.getLong("attention"), partners = rs.getLong("partners");
                    var buckets = new java.util.ArrayList<DashboardBucket>();
                    do {
                        String status = rs.getString("status");
                        if (status != null) buckets.add(new DashboardBucket(rs.getInt("days_ago"), rs.getInt("hour_no"),
                                status, rs.getLong("orders")));
                    } while (rs.next());
                    return new DashboardSummary(BookingRepository.iso(instant), attention, clients, partners, buckets);
                });
    }

    /** Insights for [today - ago - days + 1, today - ago] in Almaty calendar days; amounts are real settled payments, never estimates. */
    public DashboardInsights insights(int days, int ago, Instant instant) {
        var today = instant.atZone(BookingRepository.ZONE).toLocalDate();
        var from = today.minusDays((long) ago + days - 1).atStartOfDay(BookingRepository.ZONE).toOffsetDateTime();
        var to = today.minusDays(ago).plusDays(1).atStartOfDay(BookingRepository.ZONE).toOffsetDateTime();
        var money = jdbc.sql("""
                SELECT count(*) AS paid, coalesce(sum(amount_tenge - refunded_tenge), 0) AS turnover
                FROM payment_intent
                WHERE status IN ('succeeded', 'partially_refunded') AND created_at >= :from AND created_at < :to
                """).param("from", from).param("to", to).query((rs, n) -> new long[] {rs.getLong("paid"), rs.getLong("turnover")}).single();
        var rating = jdbc.sql("""
                SELECT count(*) AS reviews, round(avg(rating)::numeric, 2) AS rating FROM review
                WHERE published AND created_at >= :from AND created_at < :to
                """).param("from", from).param("to", to)
                .query((rs, n) -> new Object[] {rs.getLong("reviews"), rs.getBigDecimal("rating")}).single();
        var cities = jdbc.sql("""
                SELECT coalesce(nullif(btrim(o.city), ''), '-') AS city, count(*) AS orders
                FROM booking_request b JOIN service_offer o ON o.id = b.offer_id
                WHERE b.created_at >= :from AND b.created_at < :to
                GROUP BY 1 ORDER BY orders DESC, city LIMIT 5
                """).param("from", from).param("to", to).query((rs, n) -> new DashboardCity(rs.getString("city"), rs.getLong("orders"))).list();
        return new DashboardInsights(BookingRepository.iso(from), BookingRepository.iso(to), money[0], money[1],
                (Long) rating[0], (BigDecimal) rating[1], cities);
    }

    /** One snapshot, including global KPIs and a count even for empty or out-of-range pages. */
    public ControlClientPage clientPage(String q, String activity, String sort, int limit, int offset) {
        String order = switch (sort) {
            case "name" -> "lower(display_name) ASC NULLS LAST";
            case "orders" -> "orders DESC";
            case "first" -> "first_at DESC";
            default -> "last_at DESC";
        };
        String sql = """
                WITH customers AS (
                    SELECT b.consumer_subject AS subject, p.display_name, count(*) AS orders,
                           max(b.created_at) AS last_at, min(b.created_at) AS first_at,
                           max(b.created_at) >= now() - interval '720 hours' AS active,
                           min(b.created_at) >= now() - interval '168 hours' AS recent
                    FROM booking_request b LEFT JOIN user_profile p ON p.subject = b.consumer_subject
                    GROUP BY b.consumer_subject, p.display_name
                ), filtered AS (
                    SELECT * FROM customers
                    WHERE (strpos(lower(subject), lower(:q)) > 0 OR strpos(lower(coalesce(display_name, '')), lower(:q)) > 0)
                      AND (:activity = 'all' OR (:activity = 'active' AND active)
                        OR (:activity = 'inactive' AND NOT active) OR (:activity = 'recent' AND recent))
                ), totals AS (
                    SELECT count(*) AS total, count(*) FILTER (WHERE active) AS active_count,
                           count(*) FILTER (WHERE recent) AS recent_count, (SELECT count(*) FROM filtered) AS matched
                    FROM customers
                ), page AS (
                    SELECT * FROM filtered ORDER BY %s, subject LIMIT :limit OFFSET :offset
                )
                SELECT * FROM totals LEFT JOIN page ON true ORDER BY %s, subject
                """.formatted(order, order);
        return jdbc.sql(sql).param("q", q).param("activity", activity).param("limit", limit).param("offset", offset)
                .query(rs -> {
                    rs.next();
                    long total = rs.getLong("total"), active = rs.getLong("active_count");
                    long recent = rs.getLong("recent_count"), matched = rs.getLong("matched");
                    var items = new java.util.ArrayList<ControlClientView>();
                    do {
                        String subject = rs.getString("subject");
                        if (subject != null) items.add(new ControlClientView(subject, rs.getString("display_name"), rs.getInt("orders"),
                                BookingRepository.iso(rs.getObject("last_at", OffsetDateTime.class)), BookingRepository.iso(rs.getObject("first_at", OffsetDateTime.class))));
                    } while (rs.next());
                    return new ControlClientPage(total, active, recent, matched, items);
                });
    }

    /** Customers who placed orders: profile name when set, order count and the latest order time. No phone, address or order content. */
    public List<ControlClientView> controlClients() {
        return jdbc.sql("""
                SELECT b.consumer_subject, up.display_name, count(*), max(b.created_at), min(b.created_at)
                FROM booking_request b LEFT JOIN user_profile up ON up.subject = b.consumer_subject
                GROUP BY b.consumer_subject, up.display_name ORDER BY max(b.created_at) DESC LIMIT 500""")
                .query((rs, n) -> new ControlClientView(rs.getString(1), rs.getString(2), rs.getInt(3),
                        BookingRepository.iso(rs.getObject(4, OffsetDateTime.class)), BookingRepository.iso(rs.getObject(5, OffsetDateTime.class)))).list();
    }

    /** Control's view of all orders, newest first; {@code status} narrows the list when given. */
    public List<ControlOrderView> controlOrders(String status, UUID specialistId, int limit) {
        return orderHistory(status, specialistId, null, "", 0, limit);
    }

    public List<ControlOrderView> orderHistory(String status, UUID specialistId, UUID partnerId, String query, int offset, int limit) {
        return jdbc.sql("""
                SELECT b.id, b.status, o.title, p.name, sp.name, b.slot_start, b.street, b.apartment, b.created_at, b.latitude, b.longitude,
                       b.order_number, b.price_type, b.price_from, b.currency, b.slot_minutes, b.specialist_id,
                       (SELECT pi.id FROM payment_intent pi WHERE pi.order_id = b.id ORDER BY pi.created_at DESC LIMIT 1),
                       o.city, o.category_id
                FROM booking_request b JOIN service_offer o ON o.id = b.offer_id JOIN partner p ON p.id = b.partner_id
                LEFT JOIN specialist sp ON sp.id = b.specialist_id
                WHERE (CAST(:st AS text) IS NULL OR b.status = :st)
                  AND (CAST(:specialist AS uuid) IS NULL OR b.specialist_id = :specialist)
                  AND (CAST(:partner AS uuid) IS NULL OR b.partner_id = :partner)
                  AND (:query = '' OR strpos(lower(concat_ws(' ', b.order_number, o.title, b.street, b.apartment, sp.name)), lower(:query)) > 0)
                ORDER BY b.created_at DESC, b.id LIMIT :n OFFSET :offset""")
                .param("partner", partnerId).param("query", query).param("offset", offset)
                .param("st", status).param("specialist", specialistId).param("n", limit)
                .query((rs, n) -> new ControlOrderView(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getString(4),
                        rs.getString(5), BookingRepository.iso(rs.getObject(6, OffsetDateTime.class)), rs.getString(7), rs.getString(8),
                        BookingRepository.iso(rs.getObject(9, OffsetDateTime.class)), rs.getObject(10, Double.class), rs.getObject(11, Double.class),
                        rs.getString(12), rs.getString(13), rs.getObject(14, Integer.class), rs.getString(15),
                        rs.getObject(16, Integer.class), rs.getObject(17, UUID.class),
                        rs.getObject(18, UUID.class), rs.getString(19), rs.getObject(20, UUID.class))).list();
    }

    public List<AuditEntry> audit(UUID booking) {
        return jdbc.sql("SELECT id, action, actor_role, actor_subject, from_status, to_status, detail, created_at "
                        + "FROM booking_event WHERE booking_id = :b ORDER BY id")
                .param("b", booking).query((rs, n) -> new AuditEntry(rs.getLong(1), rs.getString(2), rs.getString(3), rs.getString(4),
                        rs.getString(5), rs.getString(6), rs.getString(7), BookingRepository.iso(rs.getObject(8, OffsetDateTime.class)))).list();
    }

    /** Control's companies list: profile facts plus activity counters, newest tenants first. */
    public List<ControlPartnerView> controlPartners() {
        return jdbc.sql("""
                SELECT p.id, p.name, p.trade_name, p.city, p.phone, p.created_at,
                       (SELECT count(*) FROM service_offer o WHERE o.partner_id = p.id),
                       (SELECT count(*) FROM booking_request b WHERE b.partner_id = p.id),
                       (SELECT count(*) FROM specialist s WHERE s.partner_id = p.id)
                FROM partner p ORDER BY p.created_at DESC, p.id DESC LIMIT 500""")
                .query((rs, n) -> new ControlPartnerView(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3),
                        rs.getString(4), rs.getString(5), BookingRepository.iso(rs.getObject(6, OffsetDateTime.class)),
                        rs.getLong(7), rs.getLong(8), rs.getLong(9))).list();
    }
}
