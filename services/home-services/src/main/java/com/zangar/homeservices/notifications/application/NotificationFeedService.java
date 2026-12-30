package com.zangar.homeservices.notifications.application;

import com.zangar.homeservices.notifications.application.FeedModels.Feed;
import com.zangar.homeservices.notifications.application.FeedModels.Item;
import com.zangar.homeservices.notifications.domain.Viewer;
import com.zangar.homeservices.notifications.infrastructure.NotificationAudience;
import com.zangar.homeservices.notifications.infrastructure.NotificationFeedRepository;
import com.zangar.homeservices.web.ApiException;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Notifications of the four applications. Customer: every status change of the customer's own requests made by someone else (partner,
 * specialist, Control or the system). Nothing is invented: an item exists only because a booking_event row exists. Actor identity is never exposed.
 */
@Service
public class NotificationFeedService {
    static final int LIMIT = 50;

    private final NotificationFeedRepository repository;

    NotificationFeedService(NotificationFeedRepository repository) { this.repository = repository; }

    private NotificationAudience audience(Viewer viewer, String subject) {
        return switch (viewer) {
            case CLIENT -> NotificationAudience.consumer(subject);
            case BUSINESS -> {
                var m = repository.memberOf(subject)
                        .orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN, "not_a_partner", "No partner account is linked"));
                yield "STAFF".equals(m.role()) ? NotificationAudience.partnerAssigned(m.specialistId())
                        : NotificationAudience.partner(m.partnerId());
            }
            case PRO -> {
                UUID sp = repository.specialistOf(subject)
                        .orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN, "not_a_specialist", "No specialist account is linked"));
                yield NotificationAudience.pro(sp);
            }
            case CONTROL -> NotificationAudience.control();
        };
    }

    public Feed feed(Viewer viewer, String me, long beforeId) {
        NotificationAudience a = audience(viewer, me);
        long lastRead = repository.lastRead(me, a);
        List<Item> items = repository.items(me, a, lastRead, beforeId, LIMIT);
        long unread = repository.unread(me, a, lastRead);
        return new Feed(unread, items);
    }

    /** Marks everything seen so far as read. Idempotent and monotonic (the marker never moves back). */
    @Transactional
    public void markRead(Viewer viewer, String me) {
        NotificationAudience a = audience(viewer, me);
        long max = repository.maxEventId(a);
        repository.advanceCursor(me, a, max);
    }

    /** False when the event is not part of the viewer's feed. */
    @Transactional
    public boolean markOneRead(Viewer viewer, String subject, long id) {
        NotificationAudience a = audience(viewer, subject);
        if (!repository.visible(a, id)) return false;
        repository.markSeen(subject, a, id);
        return true;
    }
}
