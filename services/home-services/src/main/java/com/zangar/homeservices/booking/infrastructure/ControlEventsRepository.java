package com.zangar.homeservices.booking.infrastructure;

import com.zangar.homeservices.shared.WireTime;
import com.zangar.homeservices.booking.application.EventsDtos.*;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.util.ArrayList;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Read-only platform event feed for Control, derived from existing records (order history, failed payments, new companies). */
@Repository
public class ControlEventsRepository {
    private static final String FEED = """
            WITH ev AS (
                SELECT 'o' || e.id AS id, 'order' AS kind, e.action AS code,
                       CASE WHEN e.action IN ('problem_reported', 'dispute_opened', 'auto_decline') OR e.to_status = 'declined' THEN 'warning'
                            WHEN e.to_status = 'completed' AND e.action NOT LIKE 'dispute%' THEN 'confirmation'
                            ELSE 'info' END AS severity,
                       e.booking_id::text AS ref_id, e.created_at AS at
                FROM booking_event e
                UNION ALL
                SELECT 'p' || p.id, 'payment', 'payment_failed', 'critical', p.order_id::text, p.updated_at
                FROM payment_intent p WHERE p.status = 'failed'
                UNION ALL
                SELECT 'c' || t.id, 'partner', 'partner_registered', 'info', t.id::text, t.created_at
                FROM partner t
            ), win AS (
                SELECT * FROM ev WHERE at >= :from AND at < :to
            )
            """;

    private final JdbcClient jdbc;

    public ControlEventsRepository(JdbcClient jdbc) { this.jdbc = jdbc; }

    /** Counts ignore the severity filter so the tabs always show the window totals; items and total honour it. */
    public EventPage page(Instant from, Instant to, String severity, int limit, int offset) {
        var f = from.atOffset(java.time.ZoneOffset.UTC);
        var t = to.atOffset(java.time.ZoneOffset.UTC);
        long[] c = new long[4];
        jdbc.sql(FEED + "SELECT severity, count(*) AS n FROM win GROUP BY severity")
                .param("from", f).param("to", t).query(rs -> {
                    switch (rs.getString("severity")) {
                        case "critical" -> c[0] = rs.getLong("n");
                        case "warning" -> c[1] = rs.getLong("n");
                        case "confirmation" -> c[2] = rs.getLong("n");
                        default -> c[3] = rs.getLong("n");
                    }
                });
        var counts = new EventCounts(c[0], c[1], c[2], c[3]);
        long total = switch (severity) {
            case "critical" -> c[0];
            case "warning" -> c[1];
            case "confirmation" -> c[2];
            case "info" -> c[3];
            default -> c[0] + c[1] + c[2] + c[3];
        };
        var items = new ArrayList<>(jdbc.sql(FEED + """
                        SELECT id, kind, code, severity, ref_id, at FROM win
                        WHERE (:sev = '' OR severity = :sev)
                        ORDER BY at DESC, id DESC LIMIT :limit OFFSET :offset
                        """)
                .param("from", f).param("to", t).param("sev", severity).param("limit", limit).param("offset", offset)
                .query((rs, n) -> new PlatformEvent(rs.getString("id"), rs.getString("kind"), rs.getString("code"),
                        rs.getString("severity"), rs.getString("ref_id"),
                        WireTime.iso(rs.getObject("at", OffsetDateTime.class)))).list());
        return new EventPage(total, counts, items);
    }
}
