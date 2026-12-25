package com.zangar.homeservices.settings.application;

import com.zangar.homeservices.notifications.domain.PushProvider;
import com.zangar.homeservices.notifications.domain.PushTemplates;
import com.zangar.homeservices.web.ApiException;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Locale;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Notification settings for Control (slot 112), read-only and honest: the template catalog is the real push catalog in code
 * (PushTemplates), channels are reported by what is actually wired, delivery numbers come from the outbox. SMS and email
 * have no provider in this service, so no template or toggle is offered for them.
 */
@Service
public class NotificationSettingsService {
    public record Channel(String key, String status, String note) {}

    public record TemplateRow(String code, String app, String event, String category, boolean highPriority, boolean silent, List<String> locales, List<String> channels) {}

    public record Delivery(long devices, long queued, long accepted, long dead, long suppressed, String lastAcceptedAt) {}

    public record Settings(List<Channel> channels, Delivery delivery, int templateTotal, List<TemplateRow> templates, int offset, int limit) {}

    private final JdbcClient jdbc;
    private final ObjectProvider<PushProvider> push;

    NotificationSettingsService(JdbcClient jdbc, ObjectProvider<PushProvider> push) {
        this.jdbc = jdbc;
        this.push = push;
    }

    @Transactional(readOnly = true)
    public Settings settings(String app, String category, String q, int offset, int limit) {
        if (app != null && !app.matches("client|business|pro|control")) throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_app", "Unknown app");
        if (category != null && !category.matches("orders|reminders|support")) throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_category", "Unknown category");
        String needle = q == null ? "" : q.strip().toLowerCase(Locale.ROOT);
        if (needle.length() > 80) throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_query", "Search text is too long");
        List<TemplateRow> all = PushTemplates.catalog().stream()
                .filter(t -> app == null || t.app().equals(app))
                .filter(t -> category == null || t.category().equals(category))
                .filter(t -> needle.isEmpty() || (t.app() + ":" + t.action()).contains(needle))
                .map(t -> new TemplateRow(t.domain() + ":" + t.app() + ":" + t.action(), t.app(), t.action(), t.category(), t.highPriority(), t.silent(),
                        t.locales(), List.of("push"))).toList();
        int off = Math.max(offset, 0), lim = Math.min(Math.max(limit, 1), 100);
        List<TemplateRow> page = all.subList(Math.min(off, all.size()), Math.min(off + lim, all.size()));
        return new Settings(channels(), delivery(), all.size(), page, off, lim);
    }

    private List<Channel> channels() {
        boolean pushOn = push.getIfAvailable() != null;
        return List.of(
                new Channel("push", pushOn ? "connected" : "not_configured", pushOn ? "Firebase Cloud Messaging sender is active" : "Push sender is disabled in this environment"),
                new Channel("sms", "not_configured", "Transactional SMS is not sent by this service (sign-in codes are issued by the identity provider)"),
                new Channel("email", "not_configured", "No email provider is connected"));
    }

    private Delivery delivery() {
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
