package com.zangar.homeservices.analytics.application;

import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.time.ZoneId;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Isolation;
import org.springframework.transaction.annotation.Transactional;

/**
 * Period analytics for the Control overview, orders, clients and finance screens (slots 088, 089, 090, 094), computed on
 * read from this service's own orders and payments. Orders are those created in the period; money is that of their paid
 * payments. A customer is an order subject with at least one order that was not declined or cancelled; subjects are
 * counted, never returned.
 */
@Service
public class OverviewService {
    public record Totals(long orders, long completed, long inProgress, long cancelled, long paidOrders, long turnoverTenge,
                         long commissionTenge, long refundedTenge) {}

    public record Day(String day, long orders, long completed, long cancelled, long turnoverTenge, long commissionTenge,
                      long refundedTenge, long newCustomers, long activeCustomers, long totalCustomers) {}

    public record Status(String status, long orders) {}

    public record Category(UUID id, String titleRu, String titleKk, String titleEn, long orders, long turnoverTenge, long commissionTenge) {}

    public record City(String city, long orders) {}

    /** Averages are null when there is no customer they can be computed from. */
    public record Customers(long total, long active, long added, long previousActive, long previousAdded, long oneOrder,
                            long twoOrders, long threeOrMore, long inactive90Days, Long avgOrdersHundredths,
                            Long avgIntervalDaysTenths) {}

    public record Overview(String from, String to, Totals totals, Totals previous, List<Day> days, List<Status> statuses,
                           List<Category> categories, List<City> cities, Customers customers, Map<String, String> definitions) {}

    private static final ZoneId ZONE = ZoneId.of("Asia/Almaty");

    private final JdbcClient jdbc;

    OverviewService(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    @Transactional(readOnly = true, isolation = Isolation.REPEATABLE_READ)
    public Overview overview(ReportFilter f) {
        ReportFilter before = f.previous();
        return new Overview(f.from().toString(), f.to().toString(), totals(f), totals(before), days(f), statuses(f), categories(f),
                cities(f), customers(f, before),
                Map.of("scope", "Orders created in the period that match the filters; money is that of their paid payments",
                        "cancelled", "Cancelled or declined orders",
                        "turnover", "Paid amount before refunds",
                        "commission", "Platform commission on the paid payments",
                        "customer", "A subject with at least one order that was not declined or cancelled"));
    }

    /** Payment amounts per order in scope. */
    private static final String MONEY = """
            , m AS (SELECT p.order_id AS id, sum(p.amount_tenge) FILTER (WHERE %s) AS turnover,
                           sum(p.commission_tenge) FILTER (WHERE %s) AS commission, sum(p.refunded_tenge) AS refunded,
                           bool_or(%s) AS paid
                    FROM payment_intent p JOIN base ON base.id = p.order_id GROUP BY p.order_id)
            """.formatted(ReportQuery.PAID, ReportQuery.PAID, ReportQuery.PAID);

    private static final String COUNTS = """
            count(*), count(*) FILTER (WHERE base.status = 'completed'),
            count(*) FILTER (WHERE base.status NOT IN ('completed', 'cancelled', 'declined')),
            count(*) FILTER (WHERE base.status IN ('cancelled', 'declined')),
            count(*) FILTER (WHERE m.paid), coalesce(sum(m.turnover), 0), coalesce(sum(m.commission), 0), coalesce(sum(m.refunded), 0)""";

    private Totals totals(ReportFilter f) {
        ReportQuery.Built b = ReportQuery.base(f);
        return jdbc.sql(b.sql() + MONEY + "SELECT " + COUNTS + " FROM base LEFT JOIN m USING (id)").params(b.params())
                .query((rs, n) -> new Totals(rs.getLong(1), rs.getLong(2), rs.getLong(3), rs.getLong(4), rs.getLong(5),
                        rs.getLong(6), rs.getLong(7), rs.getLong(8))).single();
    }

    private List<Status> statuses(ReportFilter f) {
        ReportQuery.Built b = ReportQuery.base(f);
        return jdbc.sql(b.sql() + "SELECT status, count(*) FROM base GROUP BY status ORDER BY 2 DESC, status").params(b.params())
                .query((rs, n) -> new Status(rs.getString(1), rs.getLong(2))).list();
    }

    private List<Category> categories(ReportFilter f) {
        ReportQuery.Built b = ReportQuery.base(f);
        return jdbc.sql(b.sql() + MONEY + """
                SELECT base.category_id, c.title_ru, c.title_kk, c.title_en, count(*), coalesce(sum(m.turnover), 0),
                       coalesce(sum(m.commission), 0)
                FROM base LEFT JOIN m USING (id) LEFT JOIN service_category c ON c.id = base.category_id
                GROUP BY base.category_id, c.title_ru, c.title_kk, c.title_en ORDER BY 5 DESC, c.title_ru LIMIT 100""")
                .params(b.params())
                .query((rs, n) -> new Category(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getString(4),
                        rs.getLong(5), rs.getLong(6), rs.getLong(7))).list();
    }

    private List<City> cities(ReportFilter f) {
        ReportQuery.Built b = ReportQuery.base(f);
        return jdbc.sql(b.sql() + "SELECT city, count(*) FROM base GROUP BY city ORDER BY 2 DESC, city LIMIT 100").params(b.params())
                .query((rs, n) -> new City(rs.getString(1), rs.getLong(2))).list();
    }

    /** Every customer order matching the city/category filter up to the end of the period, with each customer's first one. */
    private static ReportQuery.Built customerOrders(ReportFilter f) {
        StringBuilder sql = new StringBuilder("""
                WITH o AS (SELECT b.consumer_subject AS s, b.created_at AS t FROM booking_request b
                    JOIN service_offer so ON so.id = b.offer_id
                    WHERE b.status NOT IN ('declined', 'cancelled') AND b.created_at < :to
                """);
        Map<String, Object> params = new HashMap<>();
        params.put("to", f.to());
        if (f.city() != null) { sql.append(" AND so.city = :city"); params.put("city", f.city()); }
        if (f.categoryId() != null) { sql.append(" AND so.category_id = :category"); params.put("category", f.categoryId()); }
        sql.append("), c AS (SELECT s, min(t) AS first, max(t) AS last, count(*) AS n FROM o GROUP BY s)\n");
        return new ReportQuery.Built(sql.toString(), params);
    }

    private Customers customers(ReportFilter f, ReportFilter before) {
        ReportQuery.Built b = customerOrders(f);
        Map<String, Object> p = new HashMap<>(b.params());
        p.put("from", f.from());
        p.put("pf", before.from());
        return jdbc.sql(b.sql() + """
                SELECT count(*),
                       (SELECT count(DISTINCT s) FROM o WHERE t >= :from),
                       count(*) FILTER (WHERE first >= :from),
                       (SELECT count(DISTINCT s) FROM o WHERE t >= :pf AND t < :from),
                       count(*) FILTER (WHERE first >= :pf AND first < :from),
                       count(*) FILTER (WHERE n = 1), count(*) FILTER (WHERE n = 2), count(*) FILTER (WHERE n >= 3),
                       count(*) FILTER (WHERE last < CAST(:to AS timestamptz) - interval '90 days'),
                       round(avg(n) * 100),
                       round((avg(extract(epoch FROM last - first) / (n - 1)) FILTER (WHERE n > 1)) / 8640)
                FROM c""").params(p)
                .query((rs, n) -> new Customers(rs.getLong(1), rs.getLong(2), rs.getLong(3), rs.getLong(4), rs.getLong(5),
                        rs.getLong(6), rs.getLong(7), rs.getLong(8), rs.getLong(9), nullable(rs, 10), nullable(rs, 11))).single();
    }

    private static Long nullable(ResultSet rs, int column) throws SQLException {
        long v = rs.getLong(column);
        return rs.wasNull() ? null : v;
    }

    /** One row per Almaty calendar day of the period, zero-filled. */
    private List<Day> days(ReportFilter f) {
        ReportQuery.Built b = ReportQuery.base(f);
        String bucket = ReportQuery.bucket("day", "base.created_at");
        Map<String, long[]> orders = new HashMap<>();
        jdbc.sql(b.sql() + MONEY + "SELECT " + bucket + ", " + COUNTS + " FROM base LEFT JOIN m USING (id) GROUP BY 1")
                .params(b.params()).query((rs, n) -> {
                    orders.put(rs.getString(1), new long[] {rs.getLong(2), rs.getLong(3), rs.getLong(5), rs.getLong(7), rs.getLong(8), rs.getLong(9)});
                    return 0;
                }).list();
        ReportQuery.Built c = customerOrders(f);
        Map<String, Object> p = new HashMap<>(c.params());
        p.put("from", f.from());
        Map<String, long[]> people = new HashMap<>();
        jdbc.sql(c.sql() + "SELECT " + ReportQuery.bucket("day", "o.t") + ", count(DISTINCT o.s), count(DISTINCT o.s) FILTER (WHERE o.t = c.first) "
                        + "FROM o JOIN c ON c.s = o.s WHERE o.t >= :from GROUP BY 1")
                .params(p).query((rs, n) -> {
                    people.put(rs.getString(1), new long[] {rs.getLong(2), rs.getLong(3)});
                    return 0;
                }).list();
        long total = jdbc.sql(c.sql() + "SELECT count(*) FROM c WHERE first < :from").params(p).query(Long.class).single();
        LocalDate last = f.to().minusNanos(1_000_000).atZoneSameInstant(ZONE).toLocalDate();
        List<Day> out = new java.util.ArrayList<>();
        for (LocalDate d = f.from().atZoneSameInstant(ZONE).toLocalDate(); !d.isAfter(last); d = d.plusDays(1)) {
            long[] o = orders.getOrDefault(d.toString(), new long[6]);
            long[] who = people.getOrDefault(d.toString(), new long[2]);
            total += who[1];
            out.add(new Day(d.toString(), o[0], o[1], o[2], o[3], o[4], o[5], who[1], who[0], total));
        }
        return out;
    }
}
