package com.zangar.homeservices.analytics.application;

import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Report preview and CSV export (slot 096). Aggregates and per-order rows contain no customer identity, address, phone or
 * free text; the export is capped at {@link #MAX_EXPORT_ROWS} rows and says so when truncated. Finance reports cover the
 * payments of orders created in the period.
 */
@Service
public class ReportService {
    public static final int MAX_EXPORT_ROWS = 10_000;

    public record Metric(String key, long value, long previous) {}

    public record Point(String bucket, Map<String, Long> values) {}

    public record Preview(String type, String from, String to, String group, List<Metric> metrics, List<Point> series, Map<String, String> definitions) {}

    public record Export(String filename, List<String> header, List<List<Object>> rows, boolean truncated) {}

    private final JdbcClient jdbc;

    ReportService(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    @Transactional(readOnly = true)
    public Preview preview(ReportFilter f) {
        Map<String, Long> cur = totals(f);
        Map<String, Long> prev = totals(f.previous());
        List<Metric> metrics = new ArrayList<>();
        cur.forEach((k, v) -> metrics.add(new Metric(k, v, prev.getOrDefault(k, 0L))));
        return new Preview(f.type(), f.from().toString(), f.to().toString(), f.group(), metrics, series(f),
                Map.of("revenueTenge", "Net paid amount (paid minus refunded) of the orders in scope",
                        "scope", "Orders created in the period that match the filters; finance covers their payments"));
    }

    private Map<String, Long> totals(ReportFilter f) {
        ReportQuery.Built b = ReportQuery.base(f);
        String select = switch (f.type()) {
            case "finance" -> """
                    SELECT count(*), coalesce(sum(p.amount_tenge) FILTER (WHERE %s), 0), coalesce(sum(p.commission_tenge) FILTER (WHERE %s), 0),
                           coalesce(sum(p.refunded_tenge), 0), count(*) FILTER (WHERE p.status = 'failed')
                    FROM payment_intent p JOIN base ON base.id = p.order_id""".formatted(ReportQuery.PAID, ReportQuery.PAID);
            case "business" -> """
                    SELECT count(DISTINCT partner_id), count(*), count(*) FILTER (WHERE status = 'completed'), coalesce(sum(paid), 0) FROM base""";
            default -> """
                    SELECT count(*), count(*) FILTER (WHERE is_paid), coalesce(sum(paid), 0), count(*) FILTER (WHERE status = 'cancelled') FROM base""";
        };
        long[] v = jdbc.sql(b.sql() + select).params(b.params()).query((rs, n) -> row(rs)).single();
        return named(f.type(), v);
    }

    private static long[] row(java.sql.ResultSet rs) throws java.sql.SQLException {
        int cols = rs.getMetaData().getColumnCount();
        long[] out = new long[cols];
        for (int i = 0; i < cols; i++) out[i] = rs.getLong(i + 1);
        return out;
    }

    private static Map<String, Long> named(String type, long[] v) {
        Map<String, Long> m = new LinkedHashMap<>();
        switch (type) {
            case "finance" -> { m.put("payments", v[0]); m.put("succeededTenge", v[1]); m.put("commissionTenge", v[2]); m.put("refundedTenge", v[3]); m.put("failed", v[4]); }
            case "business" -> { m.put("activePartners", v[0]); m.put("orders", v[1]); m.put("completed", v[2]); m.put("revenueTenge", v[3]); }
            default -> {
                m.put("orders", v[0]); m.put("paidOrders", v[1]); m.put("revenueTenge", v[2]); m.put("cancelled", v[3]);
                m.put("avgCheckTenge", v[1] > 0 ? v[2] / v[1] : 0);
            }
        }
        return m;
    }

    private List<Point> series(ReportFilter f) {
        ReportQuery.Built b = ReportQuery.base(f);
        boolean finance = "finance".equals(f.type());
        String bucket = ReportQuery.bucket(f.group(), finance ? "p.created_at" : "base.created_at");
        String sql = finance
                ? b.sql() + "SELECT " + bucket + ", count(*), coalesce(sum(p.amount_tenge) FILTER (WHERE " + ReportQuery.PAID + "), 0) FROM payment_intent p JOIN base ON base.id = p.order_id GROUP BY 1 ORDER BY 1 LIMIT 400"
                : b.sql() + "SELECT " + bucket + ", count(*), coalesce(sum(paid), 0) FROM base GROUP BY 1 ORDER BY 1 LIMIT 400";
        String a = finance ? "payments" : "orders", c = finance ? "succeededTenge" : "revenueTenge";
        return jdbc.sql(sql).params(b.params()).query((rs, n) -> {
            Map<String, Long> values = new LinkedHashMap<>();
            values.put(a, rs.getLong(2));
            values.put(c, rs.getLong(3));
            return new Point(rs.getString(1), values);
        }).list();
    }

    @Transactional(readOnly = true)
    public Export export(ReportFilter f) {
        ReportQuery.Built b = ReportQuery.base(f);
        String name = "zangar-" + f.type() + "-" + f.from().toLocalDate() + "_" + f.to().toLocalDate() + ".csv";
        return switch (f.type()) {
            case "finance" -> rows(name, b, List.of("payment_id", "order_id", "created_at", "status", "provider", "amount_tenge", "commission_tenge", "refunded_tenge"), """
                    SELECT p.id, p.order_id, p.created_at, p.status, p.provider, p.amount_tenge, p.commission_tenge, p.refunded_tenge
                    FROM payment_intent p JOIN base ON base.id = p.order_id ORDER BY p.created_at DESC, p.id""");
            case "business" -> rows(name, b, List.of("partner", "orders", "completed", "cancelled", "paid_orders", "revenue_tenge"), """
                    SELECT partner, count(*), count(*) FILTER (WHERE status = 'completed'), count(*) FILTER (WHERE status = 'cancelled'),
                           count(*) FILTER (WHERE is_paid), coalesce(sum(paid), 0)
                    FROM base GROUP BY partner_id, partner ORDER BY 2 DESC, partner""");
            default -> rows(name, b, List.of("order_id", "created_at", "status", "city", "category", "partner", "paid_tenge", "is_paid"), """
                    SELECT id, created_at, status, city, category, partner, paid, is_paid FROM base ORDER BY created_at DESC, id""");
        };
    }

    private Export rows(String name, ReportQuery.Built b, List<String> header, String select) {
        List<List<Object>> rows = jdbc.sql(b.sql() + select + " LIMIT " + (MAX_EXPORT_ROWS + 1)).params(b.params()).query((rs, n) -> {
            List<Object> r = new ArrayList<>();
            for (int i = 1; i <= header.size(); i++) {
                Object o = rs.getObject(i);
                r.add(o instanceof java.sql.Timestamp || o instanceof OffsetDateTime ? rs.getObject(i, OffsetDateTime.class).toString() : o);
            }
            return r;
        }).list();
        boolean truncated = rows.size() > MAX_EXPORT_ROWS;
        return new Export(name, header, truncated ? rows.subList(0, MAX_EXPORT_ROWS) : rows, truncated);
    }
}
