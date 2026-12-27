package com.zangar.homeservices.settings.infrastructure;

import com.zangar.homeservices.settings.application.NotificationSettingsModels.Delivery;
import java.time.OffsetDateTime;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Delivery numbers from the push outbox. */
@Repository
public class PushDeliveryStatsRepository {
    private final JdbcClient jdbc;

    PushDeliveryStatsRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public Delivery delivery() {
        return jdbc.sql("""
                SELECT (SELECT count(*) FROM notification_device),
                       count(*) FILTER (WHERE status IN ('queued', 'sending')), count(*) FILTER (WHERE status = 'accepted'),
                       count(*) FILTER (WHERE status = 'dead'), count(*) FILTER (WHERE status = 'suppressed'),
                       max(updated_at) FILTER (WHERE status = 'accepted')
                FROM notification_outbox""")
                .query((rs, n) -> new Delivery(rs.getLong(1), rs.getLong(2), rs.getLong(3), rs.getLong(4), rs.getLong(5),
                        rs.getObject(6, OffsetDateTime.class) == null ? null : rs.getObject(6, OffsetDateTime.class).toString())).single();
    }
}
