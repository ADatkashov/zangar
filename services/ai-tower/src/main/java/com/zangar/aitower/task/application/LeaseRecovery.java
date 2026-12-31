package com.zangar.aitower.task.application;

import org.springframework.boot.autoconfigure.condition.ConditionalOnWebApplication;
import org.springframework.context.annotation.Configuration;
import org.springframework.scheduling.annotation.EnableScheduling;
import org.springframework.scheduling.annotation.Scheduled;

/** Expired leases are recovered even when no runtime is left to claim work. */
// Not in the one-shot migration job: a scheduler thread would keep it alive.
@ConditionalOnWebApplication
@Configuration
@EnableScheduling
class LeaseRecovery {
    private final SchedulerService scheduler;

    LeaseRecovery(SchedulerService scheduler) {
        this.scheduler = scheduler;
    }

    @Scheduled(fixedDelayString = "${zangar.ai-tower.recovery-interval:30s}")
    void recover() {
        scheduler.recoverExpired();
    }
}
