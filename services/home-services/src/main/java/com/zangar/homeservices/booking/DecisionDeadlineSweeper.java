package com.zangar.homeservices.booking;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/**
 * B1 backstop: declines pending requests past their server decision deadline even when nobody
 * opens the app. The lazy expiry on the read/decision paths covers the gaps between runs;
 * the CAS in {@code expirePending} makes the two paths race safely (exactly one event).
 */
@Component
class DecisionDeadlineSweeper {
    private static final Logger log = LoggerFactory.getLogger(DecisionDeadlineSweeper.class);

    private final BookingService service;

    DecisionDeadlineSweeper(BookingService service) { this.service = service; }

    @Scheduled(initialDelayString = "${zangar.booking.deadline-sweep-initial-ms:30000}",
            fixedDelayString = "${zangar.booking.deadline-sweep-ms:30000}")
    void sweep() {
        int expired = service.expireDueDecisions();
        if (expired > 0) log.info("auto-declined {} request(s) past their decision deadline", expired);
    }
}
