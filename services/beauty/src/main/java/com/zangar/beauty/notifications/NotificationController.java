package com.zangar.beauty.notifications;

import com.zangar.beauty.security.TenantAccess;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * Derived notifications for the three working roles. An item exists only because an
 * appointment_event row exists. Actor identity and consumer cancel reasons are never
 * exposed to other audiences.
 */
@RestController
public class NotificationController {
    static final int LIMIT = 50;

    private final JdbcClient jdbc;
    private final TenantAccess tenants;

    public NotificationController(JdbcClient jdbc, TenantAccess tenants) {
        this.jdbc = jdbc;
        this.tenants = tenants;
    }

    public record Item(
            long id,
            UUID appointmentId,
            String appointmentNumber,
            String serviceTitle,
            String action,
            String status,
            OffsetDateTime at,
            boolean read,
            String detail) {}

    public record Feed(long unread, List<Item> items) {}

    private record Audience(String scopeSql, Object scopeValue, String actorSql, boolean includeDetail) {}

    private Audience consumer(Jwt jwt) {
        return new Audience("a.consumer_subject = :v", jwt.getSubject(), "e.actor_role <> 'consumer'", true);
    }

    private Audience partner(Jwt jwt) {
        UUID partnerId = tenants.partnerOf(jwt).id();
        return new Audience("a.partner_id = :v", partnerId, "e.actor_role <> 'business'", false);
    }

    private Audience pro(Jwt jwt) {
        UUID specialistId = tenants.specialistOf(jwt).id();
        return new Audience(
                "a.specialist_id = :v",
                specialistId,
                "e.actor_role <> 'pro' AND (e.action IN ('decline','assign','cancel','start','complete','no_show','reschedule') OR (e.action = 'confirm' AND e.to_status = 'assigned'))",
                false);
    }

    private Feed feed(String subject, Audience audience) {
        long lastRead = jdbc.sql("SELECT last_read_event_id FROM user_notification_state WHERE subject = :s")
                .param("s", subject).query(Long.class).optional().orElse(0L);
        List<Item> items = jdbc.sql("""
                        SELECT e.id, e.appointment_id, a.appointment_number, a.service_title_ru,
                               e.action, e.to_status, e.created_at, e.detail
                        FROM appointment_event e
                        JOIN appointment_request a ON a.id = e.appointment_id
                        WHERE %s AND %s
                        ORDER BY e.id DESC LIMIT :n
                        """.formatted(audience.scopeSql(), audience.actorSql()))
                .param("v", audience.scopeValue())
                .param("n", LIMIT)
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
        long unread = jdbc.sql("""
                        SELECT count(*) FROM appointment_event e
                        JOIN appointment_request a ON a.id = e.appointment_id
                        WHERE %s AND %s AND e.id > :r
                        """.formatted(audience.scopeSql(), audience.actorSql()))
                .param("v", audience.scopeValue())
                .param("r", lastRead)
                .query(Long.class)
                .single();
        return new Feed(unread, items);
    }

    private ResponseEntity<Void> markRead(String subject, Audience audience) {
        long max = jdbc.sql("""
                        SELECT coalesce(max(e.id), 0) FROM appointment_event e
                        JOIN appointment_request a ON a.id = e.appointment_id
                        WHERE %s AND %s
                        """.formatted(audience.scopeSql(), audience.actorSql()))
                .param("v", audience.scopeValue())
                .query(Long.class)
                .single();
        jdbc.sql("""
                        INSERT INTO user_notification_state (subject, last_read_event_id)
                        VALUES (:s, :m)
                        ON CONFLICT (subject) DO UPDATE
                        SET last_read_event_id = GREATEST(user_notification_state.last_read_event_id, EXCLUDED.last_read_event_id),
                            updated_at = current_timestamp
                        """)
                .param("s", subject)
                .param("m", max)
                .update();
        return ResponseEntity.noContent().build();
    }

    @GetMapping("/api/v1/me/notifications")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    Feed consumerFeed(@AuthenticationPrincipal Jwt jwt) {
        return feed(jwt.getSubject(), consumer(jwt));
    }

    @PostMapping("/api/v1/me/notifications/read")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    @Transactional
    ResponseEntity<Void> consumerRead(@AuthenticationPrincipal Jwt jwt) {
        return markRead(jwt.getSubject(), consumer(jwt));
    }

    @GetMapping("/api/v1/partner/notifications")
    @PreAuthorize("hasAuthority('ROLE_business')")
    Feed partnerFeed(@AuthenticationPrincipal Jwt jwt) {
        return feed(jwt.getSubject(), partner(jwt));
    }

    @PostMapping("/api/v1/partner/notifications/read")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @Transactional
    ResponseEntity<Void> partnerRead(@AuthenticationPrincipal Jwt jwt) {
        return markRead(jwt.getSubject(), partner(jwt));
    }

    @GetMapping("/api/v1/pro/notifications")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    Feed proFeed(@AuthenticationPrincipal Jwt jwt) {
        return feed(jwt.getSubject(), pro(jwt));
    }

    @PostMapping("/api/v1/pro/notifications/read")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    @Transactional
    ResponseEntity<Void> proRead(@AuthenticationPrincipal Jwt jwt) {
        return markRead(jwt.getSubject(), pro(jwt));
    }
}
