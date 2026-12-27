package com.zangar.beauty.notifications.application;

import com.zangar.beauty.notifications.domain.Feed;
import com.zangar.beauty.notifications.domain.Item;
import com.zangar.beauty.notifications.infrastructure.Audience;
import com.zangar.beauty.notifications.infrastructure.NotificationFeedRepository;
import com.zangar.beauty.security.TenantAccess;
import java.util.List;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Derived notifications for the three working roles. An item exists only because an
 * appointment_event row exists. Actor identity and consumer cancel reasons are never
 * exposed to other audiences.
 */
@Service
public class NotificationFeedService {
    private static final int LIMIT = 50;

    private final NotificationFeedRepository notifications;
    private final TenantAccess tenants;

    NotificationFeedService(NotificationFeedRepository notifications, TenantAccess tenants) {
        this.notifications = notifications;
        this.tenants = tenants;
    }

    public Feed consumerFeed(Jwt jwt) {
        return feed(jwt.getSubject(), consumer(jwt));
    }

    @Transactional
    public void consumerRead(Jwt jwt) {
        markRead(jwt.getSubject(), consumer(jwt));
    }

    public Feed partnerFeed(Jwt jwt) {
        return feed(jwt.getSubject(), partner(jwt));
    }

    @Transactional
    public void partnerRead(Jwt jwt) {
        markRead(jwt.getSubject(), partner(jwt));
    }

    public Feed proFeed(Jwt jwt) {
        return feed(jwt.getSubject(), pro(jwt));
    }

    @Transactional
    public void proRead(Jwt jwt) {
        markRead(jwt.getSubject(), pro(jwt));
    }

    private Audience consumer(Jwt jwt) {
        return Audience.consumer(jwt.getSubject());
    }

    private Audience partner(Jwt jwt) {
        return Audience.partner(tenants.partnerOf(jwt).id());
    }

    private Audience pro(Jwt jwt) {
        return Audience.pro(tenants.specialistOf(jwt).id());
    }

    private Feed feed(String subject, Audience audience) {
        long lastRead = notifications.lastReadEventId(subject);
        List<Item> items = notifications.items(audience, lastRead, LIMIT);
        return new Feed(notifications.unread(audience, lastRead), items);
    }

    private void markRead(String subject, Audience audience) {
        notifications.saveLastRead(subject, notifications.latestEventId(audience));
    }
}
