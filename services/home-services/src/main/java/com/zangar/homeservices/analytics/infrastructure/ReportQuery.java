package com.zangar.homeservices.analytics.infrastructure;

import com.zangar.homeservices.analytics.domain.ReportFilter;
import java.util.HashMap;
import java.util.Map;

/** Builds the shared, parameterised "orders in scope" CTE so every report type applies the same filters. */
final class ReportQuery {
    private ReportQuery() {}

    static final String PAID = "p.status IN ('succeeded', 'partially_refunded')";

    record Built(String sql, Map<String, Object> params) {}

    /** CTE {@code base}: one row per booking request in the period that passes every filter. */
    static Built base(ReportFilter f) {
        StringBuilder sql = new StringBuilder("""
                WITH base AS (
                    SELECT b.id, b.created_at, b.status, b.partner_id, pa.name AS partner, o.city, c.title_ru AS category, o.category_id,
                           b.consumer_subject,
                           coalesce((SELECT sum(p.amount_tenge - p.refunded_tenge) FROM payment_intent p WHERE p.order_id = b.id AND %s), 0) AS paid,
                           EXISTS (SELECT 1 FROM payment_intent p WHERE p.order_id = b.id AND %s) AS is_paid
                    FROM booking_request b
                    JOIN service_offer o ON o.id = b.offer_id
                    JOIN partner pa ON pa.id = b.partner_id
                    LEFT JOIN service_category c ON c.id = o.category_id
                    WHERE b.created_at >= :from AND b.created_at < :to
                """.formatted(PAID, PAID));
        Map<String, Object> params = new HashMap<>();
        params.put("from", f.from());
        params.put("to", f.to());
        if (f.city() != null) { sql.append(" AND o.city = :city"); params.put("city", f.city()); }
        if (f.categoryId() != null) { sql.append(" AND o.category_id = :category"); params.put("category", f.categoryId()); }
        if (f.partnerId() != null) { sql.append(" AND b.partner_id = :partner"); params.put("partner", f.partnerId()); }
        if (!f.statuses().isEmpty()) { sql.append(" AND b.status IN (:statuses)"); params.put("statuses", f.statuses()); }
        if (f.paidOnly()) sql.append(" AND EXISTS (SELECT 1 FROM payment_intent p WHERE p.order_id = b.id AND ").append(PAID).append(")");
        sql.append(")\n");
        return new Built(sql.toString(), params);
    }

    /** Grouping bucket in Almaty time; the unit comes from a fixed set (validated in ReportFilter), never from user text. */
    static String bucket(String group, String column) {
        String unit = switch (group) {
            case "week" -> "week";
            case "month" -> "month";
            default -> "day";
        };
        return "date_trunc('" + unit + "', " + column + " AT TIME ZONE 'Asia/Almaty')::date";
    }
}
