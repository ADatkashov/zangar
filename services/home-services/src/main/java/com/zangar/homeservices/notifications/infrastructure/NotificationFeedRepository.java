package com.zangar.homeservices.notifications.infrastructure;

import com.zangar.homeservices.shared.WireTime;
import com.zangar.homeservices.notifications.application.FeedModels.Item;
import java.time.ZoneId;
import java.time.format.DateTimeFormatter;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Feed items are booking events; read state is a per-application cursor plus individually seen events. */
@Repository
public class NotificationFeedRepository {
    private static final DateTimeFormatter ISO = DateTimeFormatter.ISO_OFFSET_DATE_TIME;
    private static final ZoneId ZONE = WireTime.ZONE;

    private final JdbcClient jdbc;

    NotificationFeedRepository(JdbcClient jdbc) { this.jdbc = jdbc; }

    public record Member(UUID partnerId, String role, UUID specialistId) {}

    public Optional<Member> memberOf(String subject) {
        return jdbc.sql("SELECT partner_id, role, specialist_id FROM partner_member WHERE subject = :s").param("s", subject)
                .query((rs, i) -> new Member(rs.getObject(1, UUID.class), rs.getString(2), rs.getObject(3, UUID.class))).optional();
    }

    /** Active, unrestricted specialists only. */
    public Optional<UUID> specialistOf(String subject) {
        return jdbc.sql("SELECT id FROM specialist WHERE subject = :s AND active AND NOT restricted").param("s", subject).query(UUID.class).optional();
    }

    public long lastRead(String me, NotificationAudience a) {
        return jdbc.sql("SELECT last_read_event_id FROM notification_cursor WHERE subject = :s AND app=:app").param("s", me).param("app", a.app()).query(Long.class).optional().orElse(0L);
    }

    public List<Item> items(String me, NotificationAudience a, long lastRead, long beforeId, int limit) {
        return jdbc.sql("""
                SELECT e.id, e.booking_id, o.title, e.action, e.to_status, e.created_at, b.order_number, b.street, b.apartment, e.detail,
                       EXISTS(SELECT 1 FROM notification_seen WHERE subject=:me AND app=:app AND event_id=e.id)
                FROM booking_event e
                JOIN booking_request b ON b.id = e.booking_id
                JOIN service_offer o ON o.id = b.offer_id
                WHERE %s AND %s
                AND e.id < :before ORDER BY e.id DESC LIMIT :n""".formatted(a.scopeSql(), a.actorSql()))
                .param("v", a.scopeValue()).param("n", limit).param("before", beforeId).param("me", me).param("app", a.app())
                .query((rs, i) -> new Item(rs.getLong(1), rs.getObject(2, UUID.class), rs.getString(3), rs.getString(4), rs.getString(5),
                        rs.getObject(6, java.time.OffsetDateTime.class).atZoneSameInstant(ZONE).format(ISO), rs.getLong(1) <= lastRead || rs.getBoolean(11), rs.getString(7), rs.getString(8), rs.getString(9), rs.getString(10)))
                .list();
    }

    public long unread(String me, NotificationAudience a, long lastRead) {
        return jdbc.sql("""
                SELECT count(*) FROM booking_event e JOIN booking_request b ON b.id = e.booking_id
                WHERE %s AND %s AND e.id > :r
                  AND NOT EXISTS(SELECT 1 FROM notification_seen WHERE subject=:me AND app=:app AND event_id=e.id)""".formatted(a.scopeSql(), a.actorSql()))
                .param("v", a.scopeValue()).param("r", lastRead).param("me", me).param("app", a.app()).query(Long.class).single();
    }

    public long maxEventId(NotificationAudience a) {
        return jdbc.sql("""
                SELECT coalesce(max(e.id), 0) FROM booking_event e JOIN booking_request b ON b.id = e.booking_id
                WHERE %s AND %s""".formatted(a.scopeSql(), a.actorSql())).param("v", a.scopeValue()).query(Long.class).single();
    }

    /** Monotonic: the marker never moves back. */
    public void advanceCursor(String me, NotificationAudience a, long max) {
        jdbc.sql("""
                INSERT INTO notification_cursor(subject,app,last_read_event_id) VALUES (:s,:app,:m)
                ON CONFLICT (subject,app) DO UPDATE SET last_read_event_id=greatest(notification_cursor.last_read_event_id,excluded.last_read_event_id)
                """).param("s", me).param("app",a.app()).param("m", max).update();
    }

    public boolean visible(NotificationAudience a, long id) {
        return jdbc.sql("""
                SELECT EXISTS(SELECT 1 FROM booking_event e JOIN booking_request b ON b.id=e.booking_id
                              WHERE e.id=:id AND %s AND %s)
                """.formatted(a.scopeSql(), a.actorSql())).param("v", a.scopeValue()).param("id", id).query(Boolean.class).single();
    }

    public void markSeen(String subject, NotificationAudience a, long id) {
        jdbc.sql("INSERT INTO notification_seen(subject,app,event_id) VALUES(?,?,?) ON CONFLICT DO NOTHING")
                .params(subject,a.app(),id).update();
    }
}
