package com.zangar.homeservices.marketing.application;

import com.zangar.homeservices.marketing.application.AutomationModels.RunResult;
import io.micrometer.core.instrument.Counter;
import io.micrometer.core.instrument.MeterRegistry;
import java.util.List;
import org.springframework.stereotype.Component;

/**
 * Marketing counters (docs/marketing/OBSERVABILITY.md). Tag values come from fixed sets in code only: never a subject, id,
 * campaign, city or free text.
 */
@Component
public class MarketingMetrics {
    private static final String RUNS = "zangar.marketing.automation.runs";
    private static final String JOBS = "zangar.marketing.automation.jobs";

    private final MeterRegistry meters;

    MarketingMetrics(MeterRegistry meters) {
        this.meters = meters;
        // Registered at start so that the first failure or dead letter is already an increase for an alert.
        List.of("completed", "failed").forEach(result -> counter(RUNS, "result", result));
        List.of("sent", "task", "skipped", "deferred", "failed", "dead").forEach(outcome -> counter(JOBS, "outcome", outcome));
    }

    void automationRun(RunResult r) {
        counter(RUNS, "result", "completed").increment();
        jobs("sent", r.sent());
        jobs("task", r.tasksCreated());
        jobs("skipped", r.skipped());
        jobs("deferred", r.deferred());
        jobs("failed", r.failed());
        jobs("dead", r.dead());
    }

    void automationRunFailed() {
        counter(RUNS, "result", "failed").increment();
    }

    void spendGateRefused(String blockerCode) {
        counter("zangar.marketing.spend_gate.refusals", "reason", blockerCode).increment();
    }

    /** {@code channel} is the key of a registered provider. */
    public void messageDryRun(String channel, boolean ready) {
        counter("zangar.marketing.message.dry_runs", "channel", channel, "result", ready ? "ready" : "blocked").increment();
    }

    /** {@code agent} is an id of the agent catalog. */
    public void agentTask(String agent, String status) {
        counter("zangar.marketing.ai.agent_tasks", "agent", agent, "status", status).increment();
    }

    public void agentReview(String agent, String decision) {
        counter("zangar.marketing.ai.agent_reviews", "agent", agent, "decision", decision).increment();
    }

    private void jobs(String outcome, int count) {
        counter(JOBS, "outcome", outcome).increment(count);
    }

    private Counter counter(String name, String... tags) {
        return meters.counter(name, tags);
    }
}
