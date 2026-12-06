package com.zangar.homeservices.notifications;

import java.time.ZoneId;
import java.time.format.DateTimeFormatter;
import java.util.List;
import java.util.UUID;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

/**
 * The customer's notifications: every status change of the customer's own requests made by someone else (partner, specialist, Control or the
 * system). Nothing is invented: an item exists only because a booking_event row exists. Actor identity is never exposed.
 */
@RestController
@RequestMapping("/api/v1/me/notifications")
class NotificationController {
    private static final DateTimeFormatter ISO = DateTimeFormatter.ISO_OFFSET_DATE_TIME;
    private static final ZoneId ZONE = ZoneId.of("Asia/Almaty");
    static final int LIMIT = 50;

    private final JdbcClient jdbc;

    NotificationController(JdbcClient jdbc) { this.jdbc = jdbc; }

    record Item(long id, UUID bookingId, String serviceTitle, String action, String status, String at, boolean read) {}

    record Feed(long unread, List<Item> items) {}

    @GetMapping
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    Feed feed(@AuthenticationPrincipal Jwt jwt) {
        String me = jwt.getSubject();
        long lastRead = jdbc.sql("SELECT last_read_event_id FROM user_notification_state WHERE subject = :s").param("s", me).query(Long.class).optional().orElse(0L);
        List<Item> items = jdbc.sql("""
                SELECT e.id, e.booking_id, o.title, e.action, e.to_status, e.created_at
                FROM booking_event e
                JOIN booking_request b ON b.id = e.booking_id
                JOIN service_offer o ON o.id = b.offer_id
                WHERE b.consumer_subject = :s AND e.actor_role <> 'consumer'
                ORDER BY e.id DESC LIMIT :n""")
                .param("s", me).param("n", LIMIT)
                .query((rs, i) -> new Item(rs.getLong(1), rs.getObject(2, UUID.class), rs.getString(3), rs.getString(4), rs.getString(5),
                        rs.getObject(6, java.time.OffsetDateTime.class).atZoneSameInstant(ZONE).format(ISO), rs.getLong(1) <= lastRead))
                .list();
        long unread = jdbc.sql("""
                SELECT count(*) FROM booking_event e JOIN booking_request b ON b.id = e.booking_id
                WHERE b.consumer_subject = :s AND e.actor_role <> 'consumer' AND e.id > :r""")
                .param("s", me).param("r", lastRead).query(Long.class).single();
        return new Feed(unread, items);
    }

    /** Marks everything seen so far as read. Idempotent and monotonic (the marker never moves back). */
    @PostMapping("/read")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    @Transactional
    ResponseEntity<Void> markRead(@AuthenticationPrincipal Jwt jwt) {
        String me = jwt.getSubject();
        long max = jdbc.sql("""
                SELECT coalesce(max(e.id), 0) FROM booking_event e JOIN booking_request b ON b.id = e.booking_id
                WHERE b.consumer_subject = :s AND e.actor_role <> 'consumer'""").param("s", me).query(Long.class).single();
        jdbc.sql("""
                INSERT INTO user_notification_state(subject, last_read_event_id) VALUES (:s, :m)
                ON CONFLICT (subject) DO UPDATE SET last_read_event_id = GREATEST(user_notification_state.last_read_event_id, EXCLUDED.last_read_event_id),
                                                    updated_at = current_timestamp""").param("s", me).param("m", max).update();
        return ResponseEntity.noContent().build();
    }
}
