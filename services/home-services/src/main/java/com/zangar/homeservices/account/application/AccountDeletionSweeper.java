package com.zangar.homeservices.account.application;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/** Carries out due deletion requests. Off by default: what must be retained, and for how long, is an owner decision. */
@Component
@ConditionalOnProperty(name = "zangar.account-deletion.execute", havingValue = "true")
class AccountDeletionSweeper {
    private static final Logger log = LoggerFactory.getLogger(AccountDeletionSweeper.class);

    private final AccountDeletionService service;

    AccountDeletionSweeper(AccountDeletionService service) { this.service = service; }

    @Scheduled(initialDelayString = "${zangar.account-deletion.sweep-initial-ms:60000}",
            fixedDelayString = "${zangar.account-deletion.sweep-ms:3600000}")
    void sweep() {
        int completed = service.executeDue();
        if (completed > 0) log.info("completed {} account deletion(s)", completed);
    }
}
