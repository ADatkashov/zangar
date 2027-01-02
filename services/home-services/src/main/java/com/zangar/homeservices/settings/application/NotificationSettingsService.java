package com.zangar.homeservices.settings.application;

import com.zangar.homeservices.notifications.domain.PushProvider;
import com.zangar.homeservices.notifications.domain.PushTemplates;
import com.zangar.homeservices.settings.application.NotificationSettingsModels.Channel;
import com.zangar.homeservices.settings.application.NotificationSettingsModels.Settings;
import com.zangar.homeservices.settings.application.NotificationSettingsModels.TemplateRow;
import com.zangar.homeservices.settings.infrastructure.PushDeliveryStatsRepository;
import com.zangar.homeservices.web.ApiException;
import java.util.List;
import java.util.Locale;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Notification settings for Control (slot 112), read-only and honest: the template catalog is the real push catalog in code
 * (PushTemplates), channels are reported by what is actually wired, delivery numbers come from the outbox. SMS and email
 * have no provider in this service, so no template or toggle is offered for them.
 */
@Service
public class NotificationSettingsService {
    private final PushDeliveryStatsRepository repository;
    private final ObjectProvider<PushProvider> push;

    NotificationSettingsService(PushDeliveryStatsRepository repository, ObjectProvider<PushProvider> push) {
        this.repository = repository;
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
        return new Settings(channels(), repository.delivery(), all.size(), page, off, lim);
    }

    private List<Channel> channels() {
        boolean pushOn = push.getIfAvailable() != null;
        return List.of(
                new Channel("push", pushOn ? "connected" : "not_configured", pushOn ? "Firebase Cloud Messaging sender is active" : "Push sender is disabled in this environment",
                        pushOn ? "push_active" : "push_disabled"),
                new Channel("sms", "not_configured", "Transactional SMS is not sent by this service (sign-in codes are issued by the identity provider)", "sms_identity_only"),
                new Channel("email", "not_configured", "No email provider is connected", "email_no_provider"));
    }
}
