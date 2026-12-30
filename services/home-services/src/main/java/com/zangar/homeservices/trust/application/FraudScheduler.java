package com.zangar.homeservices.trust.application;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/** Periodic rule evaluation; switched off with {@code zangar.fraud.evaluation-enabled=false}. */
@Component
@ConditionalOnProperty(name = "zangar.fraud.evaluation-enabled", havingValue = "true", matchIfMissing = true)
class FraudScheduler {
    private static final Logger log = LoggerFactory.getLogger(FraudScheduler.class);

    private final FraudEvaluation evaluation;

    FraudScheduler(FraudEvaluation evaluation) {
        this.evaluation = evaluation;
    }

    @Scheduled(initialDelayString = "${zangar.fraud.evaluation-initial-delay:PT2M}",
            fixedDelayString = "${zangar.fraud.evaluation-interval:PT5M}")
    void run() {
        try {
            evaluation.evaluate();
        } catch (RuntimeException e) {
            log.warn("risk evaluation failed: {}", e.getClass().getSimpleName()); // no subjects or data in logs
        }
    }
}
