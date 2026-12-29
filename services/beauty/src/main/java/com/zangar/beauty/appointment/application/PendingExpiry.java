package com.zangar.beauty.appointment.application;

import com.zangar.beauty.appointment.infrastructure.AppointmentWriteRepository;
import java.time.Clock;
import java.time.Instant;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.scheduling.annotation.EnableScheduling;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

/**
 * Releases the time held by requests nobody answered. The visit becomes cancelled by the system, which every app
 * already understands, and the client is told through the usual feed and push.
 */
@Component
@EnableScheduling
public class PendingExpiry {
    private static final Logger log = LoggerFactory.getLogger(PendingExpiry.class);
    private static final int BATCH = 200;

    private final AppointmentWriteRepository writes;
    private final BookingSettings settings;
    private final Clock clock;

    PendingExpiry(AppointmentWriteRepository writes, BookingSettings settings, Clock clock) {
        this.writes = writes;
        this.settings = settings;
        this.clock = clock;
    }

    @Scheduled(initialDelayString = "${zangar.booking.expiry.initial-delay:PT30S}",
            fixedDelayString = "${zangar.booking.expiry.interval:PT1M}")
    @Transactional
    public void expire() {
        Instant now = clock.instant();
        Instant since = settings.pendingTtl().isZero() ? null : now.minus(settings.pendingTtl());
        int expired = writes.expirePending(now, since, BATCH);
        if (expired > 0) log.info("expired {} unanswered booking requests", expired);
    }
}
