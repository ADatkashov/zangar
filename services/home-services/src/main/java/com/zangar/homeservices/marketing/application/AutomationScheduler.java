package com.zangar.homeservices.marketing.application;

import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/**
 * Runs enabled automations. Off by default (zangar.marketing.automation-scheduler-enabled=true to enable); even then nothing
 * happens while the flag marketing.automation is off or the emergency stop is set.
 */
@Component
@ConditionalOnProperty(name = "zangar.marketing.automation-scheduler-enabled", havingValue = "true")
public class AutomationScheduler {
    private static final Logger LOG = LoggerFactory.getLogger(AutomationScheduler.class);
    static final String ACTOR = "system:scheduler";

    private final AutomationRunner runner;

    AutomationScheduler(AutomationRunner runner) {
        this.runner = runner;
    }

    @Scheduled(initialDelayString = "${zangar.marketing.automation-initial-ms:60000}", fixedDelayString = "${zangar.marketing.automation-ms:60000}")
    public void tick() {
        for (UUID id : runner.runnable()) {
            try {
                runner.run(ACTOR, id);
            } catch (RuntimeException e) {
                LOG.warn("marketing automation {} skipped: {}", id, e.getClass().getSimpleName());
            }
        }
    }
}
