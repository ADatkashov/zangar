package com.zangar.aitower.task.application;

import com.zangar.aitower.config.TowerProperties;
import com.zangar.aitower.governance.application.GovernanceService;
import com.zangar.aitower.governance.domain.Risk;
import com.zangar.aitower.registry.application.RegistryService;
import com.zangar.aitower.registry.domain.Agent;
import com.zangar.aitower.security.Caller;
import com.zangar.aitower.shared.Audit;
import com.zangar.aitower.task.domain.Resources;
import com.zangar.aitower.task.domain.Run;
import com.zangar.aitower.task.domain.Task;
import com.zangar.aitower.task.domain.TaskStatus;
import com.zangar.aitower.task.infrastructure.RunRepository;
import com.zangar.aitower.task.infrastructure.TaskRepository;
import com.zangar.aitower.web.ApiException;
import java.math.BigDecimal;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Dispatch by lease: a runtime pulls work, confirms it received it, keeps the lease alive and reports the result. */
@Service
public class SchedulerService {
    /** {@code feedback} is why the previous attempt came back; {@code previousSessionId} is resumable by the same runner. */
    public record Assignment(UUID runId, UUID leaseToken, Instant leaseUntil, Task task, Agent agent,
                             String previousSessionId, String feedback) {}

    public record Outcome(boolean succeeded, boolean cancelled, String summary, List<String> evidence, String errorCode,
                          BigDecimal costUsd, String costBasis) {}

    private final TaskRepository tasks;
    private final RunRepository runs;
    private final RegistryService registry;
    private final GovernanceService governance;
    private final TowerProperties properties;
    private final Audit audit;
    private final Clock clock;

    SchedulerService(TaskRepository tasks, RunRepository runs, RegistryService registry, GovernanceService governance,
                     TowerProperties properties, Audit audit, Clock clock) {
        this.tasks = tasks;
        this.runs = runs;
        this.registry = registry;
        this.governance = governance;
        this.properties = properties;
        this.audit = audit;
        this.clock = clock;
    }

    @Transactional
    public Optional<Assignment> claim(Caller runner) {
        runs.lockScheduler();
        recoverExpired();
        Instant now = clock.instant();
        if (governance.emergencyStop() || runs.live().size() >= properties.maxParallelRuns()
                || runs.startedSince(now.minus(Duration.ofDays(1))) >= properties.dailyRunLimit()) {
            return Optional.empty();
        }
        List<Run> live = runs.live();
        List<List<String>> leased = live.stream().map(r -> tasks.get(r.taskId()).orElseThrow().resources()).toList();
        for (String agentId : runner.agentIds()) {
            Agent agent = registry.require(agentId);
            if (agent.paused() || live.stream().anyMatch(r -> r.agentId().equals(agentId))) {
                continue;
            }
            for (Task task : tasks.runnable(agentId, now)) {
                if (leased.stream().noneMatch(paths -> Resources.overlap(paths, task.resources())) && admitted(task)) {
                    return Optional.of(start(runner, agent, task, now));
                }
            }
        }
        return Optional.empty();
    }

    private boolean admitted(Task task) {
        String hash = GovernanceService.paramsHash(task.risk(), task.title(), task.description(),
                task.assigneeId());
        if (governance.admit(task.id(), task.risk(), hash)) {
            return true;
        }
        governance.ensureRequested(task.id(), task.risk(), hash, false);
        return false;
    }

    private Assignment start(Caller runner, Agent agent, Task task, Instant now) {
        String previous = runs.forTask(task.id()).stream()
                .filter(r -> r.principalId().equals(runner.id()) && r.agentId().equals(agent.id()) && r.sessionId() != null)
                .reduce((a, b) -> b).map(Run::sessionId).orElse(null);
        var run = new Run(UUID.randomUUID(), task.id(), agent.id(), runner.id(), UUID.randomUUID(),
                now.plus(properties.lease()), "CLAIMED", false, null, null, List.of(), null, null, "UNKNOWN", now, null);
        runs.add(run);
        tasks.attempted(task.id(), now);
        audit.record(runner.name(), "run.claim", run.id(), "task=" + task.id() + " agent=" + agent.id());
        return new Assignment(run.id(), run.leaseToken(), run.leaseUntil(), tasks.get(task.id()).orElseThrow(), agent, previous,
                task.blocker());
    }

    /** The runtime confirms that its session received the task. */
    @Transactional
    public void acknowledge(Caller runner, UUID runId, UUID leaseToken, String sessionId) {
        Run run = owned(runner, runId, leaseToken);
        requireLive(run);
        if (sessionId == null || sessionId.isBlank()) {
            throw ApiException.badRequest("session_required", "Acknowledgement names the runtime session");
        }
        runs.acknowledge(runId, sessionId, clock.instant().plus(properties.lease()));
        audit.record(runner.name(), "run.acknowledge", runId, "");
    }

    /** @return true when the runtime should stop. */
    @Transactional
    public boolean heartbeat(Caller runner, UUID runId, UUID leaseToken) {
        Run run = owned(runner, runId, leaseToken);
        requireLive(run);
        runs.extend(runId, clock.instant().plus(properties.lease()));
        return run.cancelRequested() || governance.emergencyStop();
    }

    /** Idempotent for the holder of the lease: reporting the same ending twice changes nothing. */
    @Transactional
    public void finish(Caller runner, UUID runId, UUID leaseToken, Outcome outcome) {
        Run run = owned(runner, runId, leaseToken);
        String state = outcome.cancelled() ? "CANCELLED" : outcome.succeeded() ? "SUCCEEDED" : "FAILED";
        if (state.equals(run.state())) {
            return;
        }
        requireLive(run);
        if (outcome.succeeded() && run.sessionId() == null) {
            throw ApiException.conflict("not_acknowledged", "A result is accepted only from an acknowledged run");
        }
        var finished = new Run(run.id(), run.taskId(), run.agentId(), run.principalId(), run.leaseToken(), run.leaseUntil(),
                state, run.cancelRequested(), run.sessionId(), outcome.summary(),
                outcome.evidence() == null ? List.of() : outcome.evidence(), outcome.errorCode(), outcome.costUsd(),
                outcome.costBasis() == null ? "UNKNOWN" : outcome.costBasis(), run.startedAt(), clock.instant());
        runs.finish(finished);
        Task task = tasks.lock(run.taskId()).orElseThrow();
        // A stop asked by the owner holds whatever the runtime reports.
        switch (run.cancelRequested() ? "CANCELLED" : state) {
            case "SUCCEEDED" -> tasks.update(task.id(), TaskStatus.IN_REVIEW, null, clock.instant());
            case "CANCELLED" -> tasks.update(task.id(), TaskStatus.BLOCKED, "stopped; reassign to resume", clock.instant());
            default -> retryOrBlock(task, outcome.errorCode());
        }
        audit.record(runner.name(), "run.finish", runId, state);
    }

    /** A dead runtime loses its lease; the task is queued again or parked for a person. */
    @Transactional
    public void recoverExpired() {
        for (Run run : runs.expired(clock.instant())) {
            runs.finish(new Run(run.id(), run.taskId(), run.agentId(), run.principalId(), run.leaseToken(), run.leaseUntil(),
                    "EXPIRED", run.cancelRequested(), run.sessionId(), run.summary(), run.evidence(), "lease_expired",
                    run.costUsd(), run.costBasis(), run.startedAt(), clock.instant()));
            Task task = tasks.lock(run.taskId()).orElseThrow();
            if (run.cancelRequested()) {
                tasks.update(task.id(), TaskStatus.BLOCKED, "stopped; runtime did not confirm", clock.instant());
            } else {
                retryOrBlock(task, "lease_expired");
            }
            audit.record("SYSTEM", "run.expire", run.id(), "task=" + task.id());
        }
    }

    private void retryOrBlock(Task task, String errorCode) {
        Instant now = clock.instant();
        // Risky work is never repeated automatically: its approval was single use.
        if (task.risk() == Risk.NONE && task.attempts() < properties.maxAttempts()) {
            tasks.update(task.id(), TaskStatus.ASSIGNED, errorCode, now);
            tasks.delayUntil(task.id(), now.plus(properties.retryBackoff().multipliedBy(1L << (task.attempts() - 1))));
        } else {
            tasks.update(task.id(), TaskStatus.BLOCKED, "failed after " + task.attempts() + " attempt(s): " + errorCode, now);
        }
    }

    private Run owned(Caller runner, UUID runId, UUID leaseToken) {
        Run run = runs.lock(runId).orElseThrow(() -> ApiException.notFound("Run"));
        if (!run.principalId().equals(runner.id()) || !run.leaseToken().equals(leaseToken)) {
            throw ApiException.conflict("lease_lost", "This lease is not yours");
        }
        return run;
    }

    private void requireLive(Run run) {
        if (!run.live() || !run.leaseUntil().isAfter(clock.instant())) {
            throw ApiException.conflict("lease_lost", "The lease has ended");
        }
    }
}
