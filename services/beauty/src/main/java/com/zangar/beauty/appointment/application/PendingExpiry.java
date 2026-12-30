package com.zangar.beauty.appointment.application;

import com.zangar.beauty.shared.Shards;
import com.zangar.beauty.promo.application.PromoService;
import com.zangar.beauty.appointment.infrastructure.AppointmentWriteRepository;
import java.time.Clock;
import java.time.Instant;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * Releases the time held by requests nobody answered. The visit becomes cancelled by the system, which every app
 * already understands, and the client is told through the usual feed and push.
 */
@Component
public class PendingExpiry {
    private static final Logger log = LoggerFactory.getLogger(PendingExpiry.class);
    private static final int BATCH = 200;

    private final AppointmentWriteRepository writes;
    private final BookingSettings settings;
    private final Clock clock;

    private final Shards shards;
    private final TransactionTemplate tx;
    private final PromoService promos;

    PendingExpiry(AppointmentWriteRepository writes, BookingSettings settings, Clock clock, Shards shards,
                  PlatformTransactionManager transactions, PromoService promos) {
        this.promos = promos;
        this.shards = shards;
        this.tx = new TransactionTemplate(transactions);
        this.writes = writes;
        this.settings = settings;
        this.clock = clock;
    }

    @Scheduled(initialDelayString = "${zangar.booking.expiry.initial-delay:PT30S}",
            fixedDelayString = "${zangar.booking.expiry.interval:PT1M}")
    public void expire() {
        Instant now = clock.instant();
        Instant since = settings.pendingTtl().isZero() ? null : now.minus(settings.pendingTtl());
        shards.everyShard(() -> tx.executeWithoutResult(status -> {
            var expired = writes.expirePending(now, since, BATCH);
            expired.forEach(promos::releaseReservation);
            if (!expired.isEmpty()) log.info("expired {} unanswered booking requests", expired.size());
        }), failure -> log.warn("expiry failed on a shard: {}", failure.getClass().getSimpleName()));
    }
}
