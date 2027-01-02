package com.zangar.homeservices.marketing.application;

import com.zangar.homeservices.marketing.domain.AutomationTrigger;
import com.zangar.homeservices.web.ApiException;
import java.time.Clock;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import com.zangar.homeservices.marketing.application.AutomationModels.Action;
import com.zangar.homeservices.marketing.application.AutomationModels.Definition;
import com.zangar.homeservices.marketing.application.AutomationModels.RunResult;
import com.zangar.homeservices.marketing.domain.AutomationRetry;
import com.zangar.homeservices.marketing.infrastructure.AutomationJobRepository;
import com.zangar.homeservices.marketing.infrastructure.AutomationJobRepository.Job;
import com.zangar.homeservices.marketing.infrastructure.AutomationRepository;
import com.zangar.homeservices.marketing.infrastructure.AutomationTriggerRepository;

/**
 * One run of one enabled scenario: queue new occurrences, then act on due ones. Safe to run concurrently and repeatedly: the
 * queue's unique key, row claiming and the push send ledger give at-most-once. Not transactional on purpose (provider I/O).
 * Subjects are never logged.
 */
@Service
public class AutomationRunner {
    private static final Logger LOG = LoggerFactory.getLogger(AutomationRunner.class);
    static final int ENROLL_BATCH = 500;
    static final int PROCESS_BATCH = 200;

    private final AutomationRepository repository;
    private final AutomationTriggerRepository triggers;
    private final AutomationJobRepository jobs;
    private final MarketingPushService push;
    private final MarketingFlags flags;
    private final Clock clock;
    private final MarketingMetrics metrics;

    AutomationRunner(AutomationRepository repository, AutomationTriggerRepository triggers, AutomationJobRepository jobs,
                     MarketingPushService push, MarketingFlags flags, Clock clock,
                     MarketingMetrics metrics) {
        this.repository = repository;
        this.triggers = triggers;
        this.jobs = jobs;
        this.push = push;
        this.flags = flags;
        this.clock = clock;
        this.metrics = metrics;
    }

    private static final class Tally {
        int enrolled, sent, tasks, skipped, deferred, failed, dead;

        RunResult result() {
            return new RunResult(enrolled, sent, tasks, skipped, deferred, failed, dead);
        }
    }

    /** Ids of the scenarios the worker should run; empty while the flag is off or everything is stopped. */
    public List<UUID> runnable() {
        return flags.enabled(AutomationService.FLAG) ? repository.enabledIds() : List.of();
    }

    public RunResult run(String actor, UUID id) {
        flags.require(AutomationService.FLAG);
        var automation = repository.find(id)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "automation_not_found", "Automation not found"));
        if (!automation.enabled() || repository.emergencyStop()) {
            throw new ApiException(HttpStatus.CONFLICT, "automation_stopped", "The automation is disabled or stopped");
        }
        try {
            RunResult result = process(actor, id, automation);
            metrics.automationRun(result);
            return result;
        } catch (RuntimeException e) {
            metrics.automationRunFailed();
            throw e;
        }
    }

    private RunResult process(String actor, UUID id, AutomationModels.AutomationView automation) {
        Tally tally = new Tally();
        int published = automation.publishedVersion();
        Definition current = definition(id, published);
        tally.enrolled = triggers.enroll(id, published, AutomationDefinitions.delay(current),
                AutomationDefinitions.query(current, OffsetDateTime.now(clock)), ENROLL_BATCH);
        for (int i = 0; i < PROCESS_BATCH; i++) {
            var job = jobs.claim(id, OffsetDateTime.now(clock));
            if (job.isEmpty()) break;
            attempt(job.get(), tally);
        }
        RunResult result = tally.result();
        if (result.enrolled() + result.sent() + result.tasksCreated() + result.skipped() + result.deferred() + result.failed() + result.dead() > 0) {
            jobs.addRun(id, published, actor, result);
        }
        return result;
    }

    private Definition definition(UUID id, int version) {
        return repository.version(id, version).orElseThrow().definition();
    }

    private void attempt(Job job, Tally tally) {
        try {
            if (job.attempts() > AutomationRetry.MAX_ATTEMPTS) {
                dead(job, "worker_lost", tally);
            } else {
                act(job, tally);
            }
        } catch (RuntimeException e) {
            LOG.warn("marketing automation job {} failed: {}", job.id(), e.getClass().getSimpleName());
            retry(job, "error", tally);
        }
    }

    private void act(Job job, Tally tally) {
        OffsetDateTime now = OffsetDateTime.now(clock);
        Definition definition = definition(job.automationId(), job.version());
        if (job.dueAt().plus(AutomationRetry.EXPIRY).isBefore(now)) {
            skip(job, "expired", tally);
            return;
        }
        if (!triggers.stillApplies(AutomationDefinitions.query(definition, now), job.subjectRef(), job.occurrenceKey())) {
            skip(job, "no_longer_applies", tally);
            return;
        }
        Action action = definition.action();
        if ("task".equals(action.type())) {
            jobs.createTask(job, action.taskTitle().strip());
            jobs.finish(job.id(), "done", "task_created");
            tally.tasks++;
            return;
        }
        var audience = AutomationTrigger.of(definition.trigger()).orElseThrow().subject().audience().orElseThrow();
        var sent = push.sendOne(action.campaignId(), job.subjectRef(), audience);
        String outcome = sent.outcome().name().toLowerCase(java.util.Locale.ROOT);
        switch (sent.outcome()) {
            case SENT -> {
                jobs.finish(job.id(), "done", outcome);
                tally.sent++;
            }
            case NO_CONSENT, NO_DEVICE, HANDLED -> skip(job, outcome, tally);
            case QUIET, CAPPED, UNAVAILABLE -> {
                jobs.reschedule(job.id(), sent.retryAt(), outcome, false);
                tally.deferred++;
            }
            case FAILED -> retry(job, "delivery_failed", tally);
        }
    }

    private void skip(Job job, String why, Tally tally) {
        jobs.finish(job.id(), "skipped", why);
        tally.skipped++;
    }

    private void dead(Job job, String why, Tally tally) {
        jobs.finish(job.id(), "dead", why);
        tally.dead++;
    }

    private void retry(Job job, String why, Tally tally) {
        if (job.attempts() >= AutomationRetry.MAX_ATTEMPTS) {
            dead(job, why, tally);
            return;
        }
        jobs.reschedule(job.id(), OffsetDateTime.now(clock).plus(AutomationRetry.backoff(job.attempts())), why, true);
        tally.failed++;
    }
}
