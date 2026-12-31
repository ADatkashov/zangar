package com.zangar.platformcore.trust.application;

import com.zangar.platformcore.trust.infrastructure.AuditRepository;
import io.micrometer.core.instrument.MeterRegistry;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/** Removes records older than the configured period. Nothing is removed until a period is configured. */
@Component
@ConditionalOnProperty(name = "zangar.core.trust.enabled", havingValue = "true")
public class AuditRetention {
    /** The database refuses to remove anything younger, too. */
    private static final int MINIMUM_DAYS = 30;
    private static final int BATCH = 5000;

    private final AuditRepository audit;
    private final MeterRegistry meters;
    private final int days;

    AuditRetention(AuditRepository audit, MeterRegistry meters,
            @Value("${zangar.core.trust.retention-days:0}") int days) {
        if (days != 0 && days < MINIMUM_DAYS) {
            throw new IllegalStateException("zangar.core.trust.retention-days must be 0 or at least " + MINIMUM_DAYS);
        }
        this.audit = audit;
        this.meters = meters;
        this.days = days;
    }

    @Scheduled(initialDelayString = "${zangar.core.trust.retention-interval:PT6H}",
            fixedDelayString = "${zangar.core.trust.retention-interval:PT6H}")
    void sweep() {
        purge();
    }

    public long purge() {
        if (days == 0) {
            return 0;
        }
        long removed = 0;
        int batch;
        do {
            batch = audit.purge(days, BATCH);
            removed += batch;
        } while (batch == BATCH);
        meters.counter("zangar.trust.audit.purged").increment(removed);
        return removed;
    }
}
