package com.zangar.homeservices.booking.application;

import com.zangar.homeservices.booking.domain.OrderClosed;
import com.zangar.homeservices.booking.infrastructure.BookingEventRepository;
import com.zangar.homeservices.booking.infrastructure.BookingRepository;
import java.time.Clock;
import java.util.UUID;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

/**
 * B1 decision deadline. The deadline is server-owned: the sweeper declines due pendings even when nobody is looking, and the
 * lazy paths make a decision attempt lose deterministically instead of racing the sweeper.
 */
@Component
public class BookingExpiry {
    private final BookingRepository repo;
    private final BookingEventRepository events;
    private final Clock clock;

    private final ApplicationEventPublisher published;

    BookingExpiry(BookingRepository repo, BookingEventRepository events, Clock clock, ApplicationEventPublisher published) {
        this.published = published;
        this.repo = repo;
        this.events = events;
        this.clock = clock;
    }

    /** CAS-expires one request if its deadline passed; on success the audit event is the system auto-decline. */
    public boolean expireIfDue(UUID id) {
        if (!repo.expirePending(id, clock.instant())) return false;
        events.addEvent(id, "system", "system", "auto_decline", "pending", "declined", "decision_deadline_expired");
        published.publishEvent(new OrderClosed(id));
        return true;
    }

    public int expireDue(UUID partnerId, String consumer) {
        int expired = 0;
        for (UUID id : repo.duePendingIds(clock.instant(), partnerId, consumer, 100)) {
            if (expireIfDue(id)) expired++;
        }
        return expired;
    }

    /** Sweeper entry point (DecisionDeadlineSweeper): declines every due pending request, bounded per run. */
    @Transactional
    public int expireDueDecisions() { return expireDue(null, null); }
}
