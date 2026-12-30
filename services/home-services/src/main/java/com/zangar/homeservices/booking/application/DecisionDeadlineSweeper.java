package com.zangar.homeservices.booking.application;

import com.zangar.homeservices.shared.EveryShard;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/**
 * B1 backstop: declines pending requests past their server decision deadline even when nobody
 * opens the app. The lazy expiry on the read/decision paths covers the gaps between runs;
 * the CAS in {@code expirePending} makes the two paths race safely (exactly one event).
 */
// Disabled in the one-shot migrate profile: a non-daemon scheduler thread would keep that JVM alive
// after Flyway finishes and hang the job (the container smoke caught exactly this).
@Component
@ConditionalOnProperty(name = "zangar.booking.deadline-sweeper-enabled", havingValue = "true", matchIfMissing = true)
class DecisionDeadlineSweeper {
    private static final Logger log = LoggerFactory.getLogger(DecisionDeadlineSweeper.class);

    private final BookingExpiry service;

    DecisionDeadlineSweeper(BookingExpiry service) { this.service = service; }

    @EveryShard
    @Scheduled(initialDelayString = "${zangar.booking.deadline-sweep-initial-ms:30000}",
            fixedDelayString = "${zangar.booking.deadline-sweep-ms:30000}")
    void sweep() {
        int expired = service.expireDueDecisions();
        if (expired > 0) log.info("auto-declined {} request(s) past their decision deadline", expired);
    }
}
