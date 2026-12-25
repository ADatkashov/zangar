package com.zangar.homeservices.settings.application;

import java.time.OffsetDateTime;
import java.util.List;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Read-only data and service health checks for Control (slot 117 "Проверка целостности"). Never modifies data. */
@Service
public class IntegrityCheckService {
    public record Check(String key, String status, long count) {}

    public record Result(String checkedAt, String status, List<Check> checks) {}

    private final JdbcClient jdbc;

    IntegrityCheckService(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    @Transactional(readOnly = true)
    public Result run() {
        List<Check> checks = List.of(
                check("paid_order_cancelled_without_refund", """
                        SELECT count(*) FROM payment_intent p JOIN booking_request b ON b.id = p.order_id
                        WHERE p.status = 'succeeded' AND p.refunded_tenge = 0 AND b.status IN ('cancelled', 'declined')"""),
                check("push_dead_letters", "SELECT count(*) FROM notification_outbox WHERE status = 'dead'"),
                check("pending_orders_past_deadline", """
                        SELECT count(*) FROM booking_request WHERE status = 'pending' AND decision_deadline_at IS NOT NULL
                        AND decision_deadline_at < now() - interval '1 hour'"""),
                check("orders_without_events", "SELECT count(*) FROM booking_request b WHERE NOT EXISTS (SELECT 1 FROM booking_event e WHERE e.booking_id = b.id)"));
        boolean ok = checks.stream().allMatch(c -> "ok".equals(c.status()));
        return new Result(OffsetDateTime.now().toString(), ok ? "ok" : "warning", checks);
    }

    private Check check(String key, String sql) {
        long n = jdbc.sql(sql).query(Long.class).single();
        return new Check(key, n == 0 ? "ok" : "warning", n);
    }
}
