package com.zangar.homeservices.settings.infrastructure;

import java.time.OffsetDateTime;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Real activity behind each integration: today's counts and the last time something happened. */
@Repository
public class IntegrationActivityRepository {
    private final JdbcClient jdbc;

    IntegrationActivityRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public long paymentsToday() {
        return jdbc.sql("SELECT count(*) FROM payment_intent WHERE created_at >= date_trunc('day', now() AT TIME ZONE 'Asia/Almaty') AT TIME ZONE 'Asia/Almaty'")
                .query(Long.class).single();
    }

    public String lastPaymentAt() {
        return last("SELECT max(updated_at) FROM payment_intent");
    }

    public long pushesAcceptedToday() {
        return jdbc.sql("SELECT count(*) FROM notification_outbox WHERE status = 'accepted' AND updated_at >= date_trunc('day', now() AT TIME ZONE 'Asia/Almaty') AT TIME ZONE 'Asia/Almaty'")
                .query(Long.class).single();
    }

    public String lastPushAt() {
        return last("SELECT max(updated_at) FROM notification_outbox WHERE status = 'accepted'");
    }

    private String last(String sql) {
        return jdbc.sql(sql).query((rs, n) -> String.valueOf(rs.getObject(1, OffsetDateTime.class))).list().stream()
                .filter(v -> !"null".equals(v)).findFirst().orElse(null);
    }
}
