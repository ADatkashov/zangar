package com.zangar.homeservices;

import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;

/** Defer object deletion until its database row is durably removed. */
public final class AfterCommit {
    private AfterCommit() {}

    public static void run(Runnable remove) {
        if (TransactionSynchronizationManager.isSynchronizationActive()) {
            TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
                @Override public void afterCommit() { remove.run(); }
            });
        } else {
            remove.run();
        }
    }
}
