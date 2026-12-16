package com.zangar.homeservices.notifications;

import java.time.ZoneId;
import java.time.format.DateTimeFormatter;
import java.util.List;
import java.util.UUID;
import com.zangar.homeservices.web.ApiException;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

/**
 * Notifications of the three working roles. Customer: every status change of the customer's own requests made by someone else (partner, specialist, Control or the
 * system). Nothing is invented: an item exists only because a booking_event row exists. Actor identity is never exposed.
 */
@RestController
@RequestMapping("/api/v1")
class NotificationController {
    private static final DateTimeFormatter ISO = DateTimeFormatter.ISO_OFFSET_DATE_TIME;
    private static final ZoneId ZONE = ZoneId.of("Asia/Almaty");
    static final int LIMIT = 50;

    private final JdbcClient jdbc;

    NotificationController(JdbcClient jdbc) { this.jdbc = jdbc; }

    record Item(long id, UUID bookingId, String serviceTitle, String action, String status, String at, boolean read, String orderNumber, String street, String apartment, String detail) {}

    record Feed(long unread, List<Item> items) {}

    /** Which bookings and which actors count for a role. The scope column is bound server-side from the token, never from the request. */
    private record Audience(String scopeSql, Object scopeValue, String actorSql) {}

    private Audience consumer(Jwt jwt) { return new Audience("b.consumer_subject = :v", jwt.getSubject(), "e.actor_role <> 'consumer'"); }

    private Audience partner(Jwt jwt) {
        UUID p = jdbc.sql("SELECT partner_id FROM partner_member WHERE subject = :s").param("s", jwt.getSubject()).query(UUID.class).optional()
                .orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN, "not_a_partner", "No partner account is linked"));
        return new Audience("b.partner_id = :v", p, "e.actor_role <> 'business' AND e.action NOT IN ('photo_requested','photo_uploaded')");
    }

    private Audience pro(Jwt jwt) {
        UUID sp = jdbc.sql("SELECT id FROM specialist WHERE subject = :s AND active").param("s", jwt.getSubject()).query(UUID.class).optional()
                .orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN, "not_a_specialist", "No specialist account is linked"));
        return new Audience("b.specialist_id = :v", sp, "e.actor_role <> 'pro' AND e.action IN ('assign','reschedule','cancel','estimate_approved','estimate_rejected',"
                + "'completion_confirmed','review','dispute_opened','dispute_resolved','dispute_rejected')");
    }

    private Feed feed(String me, Audience a) {
        long lastRead = jdbc.sql("SELECT last_read_event_id FROM user_notification_state WHERE subject = :s").param("s", me).query(Long.class).optional().orElse(0L);
        List<Item> items = jdbc.sql("""
                SELECT e.id, e.booking_id, o.title, e.action, e.to_status, e.created_at, b.order_number, b.street, b.apartment, e.detail
                FROM booking_event e
                JOIN booking_request b ON b.id = e.booking_id
                JOIN service_offer o ON o.id = b.offer_id
                WHERE %s AND %s
                ORDER BY e.id DESC LIMIT :n""".formatted(a.scopeSql(), a.actorSql()))
                .param("v", a.scopeValue()).param("n", LIMIT)
                .query((rs, i) -> new Item(rs.getLong(1), rs.getObject(2, UUID.class), rs.getString(3), rs.getString(4), rs.getString(5),
                        rs.getObject(6, java.time.OffsetDateTime.class).atZoneSameInstant(ZONE).format(ISO), rs.getLong(1) <= lastRead, rs.getString(7), rs.getString(8), rs.getString(9), rs.getString(10)))
                .list();
        long unread = jdbc.sql("""
                SELECT count(*) FROM booking_event e JOIN booking_request b ON b.id = e.booking_id
                WHERE %s AND %s AND e.id > :r""".formatted(a.scopeSql(), a.actorSql()))
                .param("v", a.scopeValue()).param("r", lastRead).query(Long.class).single();
        return new Feed(unread, items);
    }

    /** Marks everything seen so far as read. Idempotent and monotonic (the marker never moves back). */
    private ResponseEntity<Void> markRead(String me, Audience a) {
        long max = jdbc.sql("""
                SELECT coalesce(max(e.id), 0) FROM booking_event e JOIN booking_request b ON b.id = e.booking_id
                WHERE %s AND %s""".formatted(a.scopeSql(), a.actorSql())).param("v", a.scopeValue()).query(Long.class).single();
        jdbc.sql("""
                INSERT INTO user_notification_state(subject, last_read_event_id) VALUES (:s, :m)
                ON CONFLICT (subject) DO UPDATE SET last_read_event_id = GREATEST(user_notification_state.last_read_event_id, EXCLUDED.last_read_event_id),
                                                    updated_at = current_timestamp""").param("s", me).param("m", max).update();
        return ResponseEntity.noContent().build();
    }

    @GetMapping("/me/notifications")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    Feed consumerFeed(@AuthenticationPrincipal Jwt jwt) { return feed(jwt.getSubject(), consumer(jwt)); }

    @PostMapping("/me/notifications/read")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    @Transactional
    ResponseEntity<Void> consumerRead(@AuthenticationPrincipal Jwt jwt) { return markRead(jwt.getSubject(), consumer(jwt)); }

    /** Business: new requests and everything the customer, the specialist, Control or the system did on the partner's requests. */
    @GetMapping("/partner/notifications")
    @PreAuthorize("hasAuthority('ROLE_business')")
    Feed partnerFeed(@AuthenticationPrincipal Jwt jwt) { return feed(jwt.getSubject(), partner(jwt)); }

    @PostMapping("/partner/notifications/read")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @Transactional
    ResponseEntity<Void> partnerRead(@AuthenticationPrincipal Jwt jwt) { return markRead(jwt.getSubject(), partner(jwt)); }

    /** Pro: assignments and everything the partner, the customer, Control or the system did on the specialist's jobs. */
    @GetMapping("/pro/notifications")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    Feed proFeed(@AuthenticationPrincipal Jwt jwt) { return feed(jwt.getSubject(), pro(jwt)); }

    @PostMapping("/pro/notifications/read")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    @Transactional
    ResponseEntity<Void> proRead(@AuthenticationPrincipal Jwt jwt) { return markRead(jwt.getSubject(), pro(jwt)); }
}
