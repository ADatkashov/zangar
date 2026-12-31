package com.zangar.homeservices.marketing.application;

import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/**
 * Runs the lead retention sweep on a timer. Separate from the sweeper so that the one-shot migration job can switch the
 * timer off: a scheduler thread would keep that JVM alive after migrating.
 */
@Component
@ConditionalOnProperty(name = "zangar.marketing.partner-retention.scheduled", havingValue = "true", matchIfMissing = true)
class PartnerRetentionScheduler {
    private final PartnerRetentionSweeper sweeper;

    PartnerRetentionScheduler(PartnerRetentionSweeper sweeper) {
        this.sweeper = sweeper;
    }

    @Scheduled(initialDelayString = "${zangar.marketing.partner-retention-initial-ms:60000}",
            fixedDelayString = "${zangar.marketing.partner-retention-ms:3600000}")
    void run() {
        sweeper.sweep();
    }
}
