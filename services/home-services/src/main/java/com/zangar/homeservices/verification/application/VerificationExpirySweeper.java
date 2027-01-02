package com.zangar.homeservices.verification.application;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

// Disabled in the one-shot migrate profile, like the other sweepers.
@Component
@ConditionalOnProperty(name = "zangar.verification.expiry-sweeper-enabled", havingValue = "true", matchIfMissing = true)
class VerificationExpirySweeper {
    private static final Logger log = LoggerFactory.getLogger(VerificationExpirySweeper.class);

    private final VerificationExpiry expiry;

    VerificationExpirySweeper(VerificationExpiry expiry) {
        this.expiry = expiry;
    }

    @Scheduled(initialDelayString = "${zangar.verification.expiry-initial-ms:60000}",
            fixedDelayString = "${zangar.verification.expiry-ms:300000}")
    void sweep() {
        int expired = expiry.expireDue();
        if (expired > 0) log.info("expired {} verification(s)", expired);
    }
}
