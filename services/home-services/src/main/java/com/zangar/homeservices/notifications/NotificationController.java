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
    private record Audience(String app, String scopeSql, Object scopeValue, String actorSql) {}

    private Audience consumer(Jwt jwt) { return new Audience("client", "b.consumer_subject = :v", jwt.getSubject(), "e.actor_role <> 'consumer'"); }

    private Audience partner(Jwt jwt) {
        UUID p = jdbc.sql("SELECT partner_id FROM partner_member WHERE subject = :s").param("s", jwt.getSubject()).query(UUID.class).optional()
                .orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN, "not_a_partner", "No partner account is linked"));
        return new Audience("business", "b.partner_id = :v", p, "e.actor_role <> 'business' AND e.action NOT IN ('photo_requested','photo_uploaded','photo_deleted')");
    }

    private Audience pro(Jwt jwt) {
        UUID sp = jdbc.sql("SELECT id FROM specialist WHERE subject = :s AND active AND NOT restricted").param("s", jwt.getSubject()).query(UUID.class).optional()
                .orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN, "not_a_specialist", "No specialist account is linked"));
        return new Audience("pro", "b.specialist_id = :v", sp, "e.actor_role <> 'pro' AND e.action IN ('assign','reschedule','cancel','estimate_approved','estimate_rejected',"
                + "'completion_confirmed','review','dispute_opened','dispute_resolved','dispute_rejected')");
    }

    private Feed feed(String me, Audience a, long beforeId) {
        long lastRead = jdbc.sql("SELECT last_read_event_id FROM notification_cursor WHERE subject = :s AND app=:app").param("s", me).param("app", a.app()).query(Long.class).optional().orElse(0L);
        List<Item> items = jdbc.sql("""
                SELECT e.id, e.booking_id, o.title, e.action, e.to_status, e.created_at, b.order_number, b.street, b.apartment, e.detail,
                       EXISTS(SELECT 1 FROM notification_seen WHERE subject=:me AND app=:app AND event_id=e.id)
                FROM booking_event e
                JOIN booking_request b ON b.id = e.booking_id
                JOIN service_offer o ON o.id = b.offer_id
                WHERE %s AND %s
                AND e.id < :before ORDER BY e.id DESC LIMIT :n""".formatted(a.scopeSql(), a.actorSql()))
                .param("v", a.scopeValue()).param("n", LIMIT).param("before", beforeId).param("me", me).param("app", a.app())
                .query((rs, i) -> new Item(rs.getLong(1), rs.getObject(2, UUID.class), rs.getString(3), rs.getString(4), rs.getString(5),
                        rs.getObject(6, java.time.OffsetDateTime.class).atZoneSameInstant(ZONE).format(ISO), rs.getLong(1) <= lastRead || rs.getBoolean(11), rs.getString(7), rs.getString(8), rs.getString(9), rs.getString(10)))
                .list();
        long unread = jdbc.sql("""
                SELECT count(*) FROM booking_event e JOIN booking_request b ON b.id = e.booking_id
                WHERE %s AND %s AND e.id > :r
                  AND NOT EXISTS(SELECT 1 FROM notification_seen WHERE subject=:me AND app=:app AND event_id=e.id)""".formatted(a.scopeSql(), a.actorSql()))
                .param("v", a.scopeValue()).param("r", lastRead).param("me", me).param("app", a.app()).query(Long.class).single();
        return new Feed(unread, items);
    }

    /** Marks everything seen so far as read. Idempotent and monotonic (the marker never moves back). */
    private ResponseEntity<Void> markRead(String me, Audience a) {
        long max = jdbc.sql("""
                SELECT coalesce(max(e.id), 0) FROM booking_event e JOIN booking_request b ON b.id = e.booking_id
                WHERE %s AND %s""".formatted(a.scopeSql(), a.actorSql())).param("v", a.scopeValue()).query(Long.class).single();
        jdbc.sql("""
                INSERT INTO notification_cursor(subject,app,last_read_event_id) VALUES (:s,:app,:m)
                ON CONFLICT (subject,app) DO UPDATE SET last_read_event_id=greatest(notification_cursor.last_read_event_id,excluded.last_read_event_id)
                """).param("s", me).param("app",a.app()).param("m", max).update();
        return ResponseEntity.noContent().build();
    }

    @GetMapping("/me/notifications")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    Feed consumerFeed(@AuthenticationPrincipal Jwt jwt, @RequestParam(defaultValue = "9223372036854775807") long beforeId) {
        return feed(jwt.getSubject(), consumer(jwt), beforeId);
    }

    @PostMapping("/me/notifications/read")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    @Transactional
    ResponseEntity<Void> consumerRead(@AuthenticationPrincipal Jwt jwt) { return markRead(jwt.getSubject(), consumer(jwt)); }

    /** Business: new requests and everything the customer, the specialist, Control or the system did on the partner's requests. */
    @GetMapping("/partner/notifications")
    @PreAuthorize("hasAuthority('ROLE_business')")
    Feed partnerFeed(@AuthenticationPrincipal Jwt jwt, @RequestParam(defaultValue = "9223372036854775807") long beforeId) {
        return feed(jwt.getSubject(), partner(jwt), beforeId);
    }

    @PostMapping("/partner/notifications/read")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @Transactional
    ResponseEntity<Void> partnerRead(@AuthenticationPrincipal Jwt jwt) { return markRead(jwt.getSubject(), partner(jwt)); }

    /** Pro: assignments and everything the partner, the customer, Control or the system did on the specialist's jobs. */
    @GetMapping("/pro/notifications")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    Feed proFeed(@AuthenticationPrincipal Jwt jwt, @RequestParam(defaultValue = "9223372036854775807") long beforeId) {
        return feed(jwt.getSubject(), pro(jwt), beforeId);
    }

    @PostMapping("/pro/notifications/read")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    @Transactional
    ResponseEntity<Void> proRead(@AuthenticationPrincipal Jwt jwt) { return markRead(jwt.getSubject(), pro(jwt)); }

    private Audience control(Jwt jwt) {
        return new Audience("control", "e.actor_role <> :v", "control", "e.action IN ('dispute_opened','problem_reported')");
    }

    @GetMapping("/control/notifications")
    @PreAuthorize("hasAuthority('ROLE_control')")
    Feed controlFeed(@AuthenticationPrincipal Jwt jwt, @RequestParam(defaultValue = "9223372036854775807") long beforeId) {
        return feed(jwt.getSubject(), control(jwt), beforeId);
    }

    @PostMapping("/control/notifications/read")
    @PreAuthorize("hasAuthority('ROLE_control')")
    @Transactional
    ResponseEntity<Void> controlRead(@AuthenticationPrincipal Jwt jwt) { return markRead(jwt.getSubject(), control(jwt)); }

    private ResponseEntity<Void> readOne(String subject, Audience a, long id) {
        boolean visible = jdbc.sql("""
                SELECT EXISTS(SELECT 1 FROM booking_event e JOIN booking_request b ON b.id=e.booking_id
                              WHERE e.id=:id AND %s AND %s)
                """.formatted(a.scopeSql(), a.actorSql())).param("v", a.scopeValue()).param("id", id).query(Boolean.class).single();
        if (!visible) return ResponseEntity.notFound().build();
        jdbc.sql("INSERT INTO notification_seen(subject,app,event_id) VALUES(?,?,?) ON CONFLICT DO NOTHING")
                .params(subject,a.app(),id).update();
        return ResponseEntity.noContent().build();
    }

    @PostMapping("/me/notifications/{id}/read")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    @Transactional
    ResponseEntity<Void> consumerReadOne(@AuthenticationPrincipal Jwt jwt, @PathVariable long id) {
        return readOne(jwt.getSubject(), consumer(jwt), id);
    }

    @PostMapping("/partner/notifications/{id}/read")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @Transactional
    ResponseEntity<Void> partnerReadOne(@AuthenticationPrincipal Jwt jwt, @PathVariable long id) {
        return readOne(jwt.getSubject(), partner(jwt), id);
    }

    @PostMapping("/pro/notifications/{id}/read")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    @Transactional
    ResponseEntity<Void> proReadOne(@AuthenticationPrincipal Jwt jwt, @PathVariable long id) {
        return readOne(jwt.getSubject(), pro(jwt), id);
    }

    @PostMapping("/control/notifications/{id}/read")
    @PreAuthorize("hasAuthority('ROLE_control')")
    @Transactional
    ResponseEntity<Void> controlReadOne(@AuthenticationPrincipal Jwt jwt, @PathVariable long id) {
        return readOne(jwt.getSubject(), control(jwt), id);
    }
}
