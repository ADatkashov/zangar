package com.zangar.beauty.appointment.infrastructure;

import io.micrometer.core.instrument.MeterRegistry;
import org.springframework.stereotype.Component;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;

/** Counts committed booking changes; a rolled-back change is never counted. Tags are fixed vocabularies. */
@Component
public class AppointmentMetrics {
    public static final String TRANSITIONS = "zangar.beauty.appointment.transitions";

    private final MeterRegistry meters;

    AppointmentMetrics(MeterRegistry meters) {
        this.meters = meters;
    }

    void afterCommit(String action, String actorRole, int count) {
        if (count == 0) return;
        Runnable add = () -> meters.counter(TRANSITIONS, "action", action, "actor", actorRole).increment(count);
        if (!TransactionSynchronizationManager.isSynchronizationActive()) {
            add.run();
            return;
        }
        TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
            @Override
            public void afterCommit() {
                add.run();
            }
        });
    }
}
