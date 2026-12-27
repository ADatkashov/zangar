package com.zangar.homeservices.analytics.infrastructure;

import com.zangar.homeservices.analytics.application.ReportModels.Point;
import com.zangar.homeservices.analytics.domain.ReportFilter;
import com.zangar.homeservices.web.ControlAudit;
import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Repository;

/** Report totals, series and export rows over the orders in scope. */
@Repository
public class ReportRepository {
    private final JdbcClient jdbc;

    ReportRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    /** The totals of one report type, in the column order of its query. */
    public long[] totals(ReportFilter f) {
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
        return v;
    }

    private static long[] row(java.sql.ResultSet rs) throws java.sql.SQLException {
        int cols = rs.getMetaData().getColumnCount();
        long[] out = new long[cols];
        for (int i = 0; i < cols; i++) out[i] = rs.getLong(i + 1);
        return out;
    }

    public List<Point> series(ReportFilter f) {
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

    /** Column names of the export of this report type. */
    public record Table(List<String> header, List<List<Object>> rows) {}

    public Table export(ReportFilter f, int limit) {
        ReportQuery.Built b = ReportQuery.base(f);
        return switch (f.type()) {
            case "finance" -> rows(b, List.of("payment_id", "order_id", "created_at", "status", "provider", "amount_tenge", "commission_tenge", "refunded_tenge"), """
                    SELECT p.id, p.order_id, p.created_at, p.status, p.provider, p.amount_tenge, p.commission_tenge, p.refunded_tenge
                    FROM payment_intent p JOIN base ON base.id = p.order_id ORDER BY p.created_at DESC, p.id""", limit);
            case "business" -> rows(b, List.of("partner", "orders", "completed", "cancelled", "paid_orders", "revenue_tenge"), """
                    SELECT partner, count(*), count(*) FILTER (WHERE status = 'completed'), count(*) FILTER (WHERE status = 'cancelled'),
                           count(*) FILTER (WHERE is_paid), coalesce(sum(paid), 0)
                    FROM base GROUP BY partner_id, partner ORDER BY 2 DESC, partner""", limit);
            default -> rows(b, List.of("order_id", "created_at", "status", "city", "category", "partner", "paid_tenge", "is_paid"), """
                    SELECT id, created_at, status, city, category, partner, paid, is_paid FROM base ORDER BY created_at DESC, id""", limit);
        };
    }

    private Table rows(ReportQuery.Built b, List<String> header, String select, int limit) {
        List<List<Object>> rows = jdbc.sql(b.sql() + select + " LIMIT " + (limit + 1)).params(b.params()).query((rs, n) -> {
            List<Object> r = new ArrayList<>();
            for (int i = 1; i <= header.size(); i++) {
                Object o = rs.getObject(i);
                r.add(o instanceof java.sql.Timestamp || o instanceof OffsetDateTime ? rs.getObject(i, OffsetDateTime.class).toString() : o);
            }
            return r;
        }).list();
        return new Table(header, rows);
    }

    public void audit(Jwt actor, String type) {
        ControlAudit.record(jdbc, actor, "analytics.report.export", type);
    }
}
