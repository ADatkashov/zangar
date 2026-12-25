package com.zangar.beauty.notifications.infrastructure;

import com.zangar.beauty.notifications.domain.Item;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

@Repository
public class NotificationFeedRepository {
    private final JdbcClient jdbc;

    NotificationFeedRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public long lastReadEventId(String subject) {
        return jdbc.sql("SELECT last_read_event_id FROM user_notification_state WHERE subject = :s")
                .param("s", subject).query(Long.class).optional().orElse(0L);
    }

    public List<Item> items(Audience audience, long lastRead, int limit) {
        return jdbc.sql("""
                        SELECT e.id, e.appointment_id, a.appointment_number, a.service_title_ru,
                               e.action, e.to_status, e.created_at, e.detail
                        FROM appointment_event e
                        JOIN appointment_request a ON a.id = e.appointment_id
                        WHERE %s AND %s
                        ORDER BY e.id DESC LIMIT :n
                        """.formatted(audience.scopeSql(), audience.actorSql()))
                .param("v", audience.scopeValue())
                .param("n", limit)
                .query((rs, i) -> new Item(
                        rs.getLong(1),
                        rs.getObject(2, UUID.class),
                        "BK-" + rs.getLong(3),
                        rs.getString(4),
                        rs.getString(5),
                        rs.getString(6),
                        rs.getObject(7, OffsetDateTime.class),
                        rs.getLong(1) <= lastRead,
                        audience.includeDetail() ? rs.getString(8) : null))
                .list();
    }

    public long unread(Audience audience, long lastRead) {
        return jdbc.sql("""
                        SELECT count(*) FROM appointment_event e
                        JOIN appointment_request a ON a.id = e.appointment_id
                        WHERE %s AND %s AND e.id > :r
                        """.formatted(audience.scopeSql(), audience.actorSql()))
                .param("v", audience.scopeValue())
                .param("r", lastRead)
                .query(Long.class)
                .single();
    }

    public long latestEventId(Audience audience) {
        return jdbc.sql("""
                        SELECT coalesce(max(e.id), 0) FROM appointment_event e
                        JOIN appointment_request a ON a.id = e.appointment_id
                        WHERE %s AND %s
                        """.formatted(audience.scopeSql(), audience.actorSql()))
                .param("v", audience.scopeValue())
                .query(Long.class)
                .single();
    }

    public void saveLastRead(String subject, long eventId) {
        jdbc.sql("""
                        INSERT INTO user_notification_state (subject, last_read_event_id)
                        VALUES (:s, :m)
                        ON CONFLICT (subject) DO UPDATE
                        SET last_read_event_id = GREATEST(user_notification_state.last_read_event_id, EXCLUDED.last_read_event_id),
                            updated_at = current_timestamp
                        """)
                .param("s", subject)
                .param("m", eventId)
                .update();
    }
}
