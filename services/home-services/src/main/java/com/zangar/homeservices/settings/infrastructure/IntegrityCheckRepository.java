package com.zangar.homeservices.settings.infrastructure;

import com.zangar.homeservices.web.ControlAudit;
import java.util.LinkedHashMap;
import java.util.Map;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Repository;

/** The read-only counting queries of the integrity check. */
@Repository
public class IntegrityCheckRepository {
    private final JdbcClient jdbc;

    IntegrityCheckRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    /** Violation count per check, in the order the checks are reported. */
    public Map<String, Long> violations() {
        Map<String, Long> out = new LinkedHashMap<>();
        count(out, "paid_order_cancelled_without_refund", """
                SELECT count(*) FROM payment_intent p JOIN booking_request b ON b.id = p.order_id
                WHERE p.status = 'succeeded' AND p.refunded_tenge = 0 AND b.status IN ('cancelled', 'declined')""");
        count(out, "push_dead_letters", "SELECT count(*) FROM notification_outbox WHERE status = 'dead'");
        count(out, "pending_orders_past_deadline", """
                SELECT count(*) FROM booking_request WHERE status = 'pending' AND decision_deadline_at IS NOT NULL
                AND decision_deadline_at < now() - interval '1 hour'""");
        count(out, "orders_without_events", "SELECT count(*) FROM booking_request b WHERE NOT EXISTS (SELECT 1 FROM booking_event e WHERE e.booking_id = b.id)");
        return out;
    }

    private void count(Map<String, Long> out, String key, String sql) {
        out.put(key, jdbc.sql(sql).query(Long.class).single());
    }

    public void audit(Jwt actor) {
        ControlAudit.record(jdbc, actor, "settings.maintenance.integrity_check", "platform");
    }
}
