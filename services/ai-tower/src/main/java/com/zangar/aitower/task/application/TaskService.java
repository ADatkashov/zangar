package com.zangar.aitower.task.application;

import com.zangar.aitower.governance.application.GovernanceService;
import com.zangar.aitower.governance.domain.Risk;
import com.zangar.aitower.registry.application.RegistryService;
import com.zangar.aitower.security.Caller;
import com.zangar.aitower.shared.Audit;
import com.zangar.aitower.task.domain.Review;
import com.zangar.aitower.task.domain.Run;
import com.zangar.aitower.task.domain.Task;
import com.zangar.aitower.task.domain.TaskStatus;
import com.zangar.aitower.task.domain.TaskType;
import com.zangar.aitower.task.infrastructure.RunRepository;
import com.zangar.aitower.task.infrastructure.TaskRepository;
import com.zangar.aitower.web.ApiException;
import java.math.BigDecimal;
import java.time.Clock;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class TaskService {
    static final int MAX_DEPTH = 3;
    static final int MAX_CHILDREN = 20;

    public record NewTask(TaskType type, String title, String description, String acceptance, Integer priority,
                          String assigneeId, UUID parentId, List<String> resources, Risk risk, List<UUID> dependsOn) {}

    /** A proposed step of a plan; {@code dependsOn} names keys of other steps. */
    public record PlanStep(String key, TaskType type, String title, String description, String acceptance,
                           String assigneeId, List<String> resources, Risk risk, List<String> dependsOn) {}

    public record Details(Task task, List<UUID> dependsOn, List<Run> runs, List<Review> reviews) {}

    private final TaskRepository tasks;
    private final RunRepository runs;
    private final RegistryService registry;
    private final GovernanceService governance;
    private final Audit audit;
    private final Clock clock;

    TaskService(TaskRepository tasks, RunRepository runs, RegistryService registry, GovernanceService governance,
                Audit audit, Clock clock) {
        this.tasks = tasks;
        this.runs = runs;
        this.registry = registry;
        this.governance = governance;
        this.audit = audit;
        this.clock = clock;
    }

    public List<Task> list() {
        return tasks.all();
    }

    public Map<String, Long> countByStatus() {
        return tasks.countByStatus();
    }

    /** What runtimes reported; an estimate unless a run says otherwise. */
    public BigDecimal reportedCost() {
        return runs.reportedCost();
    }

    public Details details(UUID id) {
        Task task = tasks.get(id).orElseThrow(() -> ApiException.notFound("Task"));
        return new Details(task, tasks.dependencies(id), runs.forTask(id), tasks.reviews(id));
    }

    @Transactional
    public Task create(NewTask request) {
        return insert(request, Caller.OWNER);
    }

    private Task insert(NewTask request, String initiator) {
        int depth = 0;
        if (request.parentId() != null) {
            Task parent = tasks.lock(request.parentId()).orElseThrow(() -> ApiException.notFound("Parent task"));
            depth = parent.depth() + 1;
            if (depth > MAX_DEPTH || tasks.children(parent.id()) >= MAX_CHILDREN) {
                throw ApiException.conflict("decomposition_limit", "At most 3 levels and 20 subtasks");
            }
        }
        if (request.title() == null || request.title().isBlank() || request.type() == null) {
            throw ApiException.badRequest("invalid_task", "Type and title are required");
        }
        Risk risk = request.risk() == null ? Risk.NONE : request.risk();
        var now = clock.instant();
        var task = new Task(UUID.randomUUID(), 0, request.type(), request.title(), text(request.description()), initiator,
                null, request.parentId(), depth, request.priority() == null ? 2 : request.priority(),
                text(request.acceptance()), request.resources() == null ? List.of() : request.resources(), risk,
                TaskStatus.PLANNED, null, 0, null, now, now);
        tasks.add(task);
        if (request.dependsOn() != null) {
            request.dependsOn().forEach(d -> depend(task.id(), d));
        }
        audit.record(initiator, "task.create", task.id(), task.type() + " risk=" + risk);
        if (request.assigneeId() != null) {
            assignLocked(task, request.assigneeId());
        }
        return tasks.get(task.id()).orElseThrow();
    }

    private static String text(String value) {
        return value == null ? "" : value;
    }

    private void depend(UUID taskId, UUID dependsOn) {
        tasks.get(dependsOn).orElseThrow(() -> ApiException.notFound("Dependency"));
        if (taskId.equals(dependsOn) || tasks.dependsOn(dependsOn, taskId)) {
            throw ApiException.conflict("dependency_cycle", "Dependencies must not form a cycle");
        }
        tasks.depend(taskId, dependsOn);
    }

    @Transactional
    public void addDependency(UUID taskId, UUID dependsOn) {
        Task task = locked(taskId);
        if (task.status() == TaskStatus.IN_PROGRESS || task.status().terminal()) {
            throw ApiException.conflict("invalid_state", "Dependencies cannot change now");
        }
        depend(taskId, dependsOn);
        audit.record(Caller.OWNER, "task.depend", taskId, dependsOn.toString());
    }

    @Transactional
    public void assign(UUID taskId, String agentId) {
        assignLocked(locked(taskId), agentId);
    }

    private void assignLocked(Task task, String agentId) {
        registry.require(agentId);
        boolean movable = switch (task.status()) {
            case BACKLOG, TRIAGE, PLANNED, READY, ASSIGNED, BLOCKED, REJECTED -> true;
            default -> false;
        };
        if (!movable) {
            throw ApiException.conflict("invalid_state", "A " + task.status() + " task cannot be assigned");
        }
        tasks.assign(task.id(), agentId, clock.instant());
        requestApproval(task, agentId);
        audit.record(Caller.OWNER, "task.assign", task.id(), agentId);
    }

    private void requestApproval(Task task, String assigneeId) {
        governance.ensureRequested(task.id(), task.risk(),
                GovernanceService.paramsHash(task.risk(), task.title(), task.description(), assigneeId), true);
    }

    @Transactional
    public void move(UUID taskId, TaskStatus next, String reason) {
        Task task = locked(taskId);
        if (!task.status().canMoveTo(next)) {
            throw ApiException.conflict("invalid_transition", task.status() + " cannot move to " + next);
        }
        tasks.update(taskId, next, next == TaskStatus.BLOCKED ? reason : null, clock.instant());
        audit.record(Caller.OWNER, "task.move", taskId, task.status() + " -> " + next);
    }

    @Transactional
    public void prioritise(UUID taskId, int priority) {
        locked(taskId);
        if (priority < 0 || priority > 3) {
            throw ApiException.badRequest("invalid_priority", "Priority is 0 to 3");
        }
        tasks.prioritise(taskId, priority, clock.instant());
        audit.record(Caller.OWNER, "task.priority", taskId, Integer.toString(priority));
    }

    /** Asks the runtime to stop; the task changes only when the runtime reports or the lease ends. */
    @Transactional
    public void cancel(UUID taskId) {
        // No claim can start a run meanwhile; then run rows before the task row, as in finish and lease recovery.
        runs.lockScheduler();
        runs.requestCancel(taskId);
        Task task = locked(taskId);
        if (task.status().terminal()) {
            throw ApiException.conflict("invalid_state", "Task is already closed");
        }
        if (task.status() != TaskStatus.IN_PROGRESS) {
            tasks.update(taskId, TaskStatus.CANCELLED, null, clock.instant());
        }
        audit.record(Caller.OWNER, "task.cancel", taskId, task.status().name());
    }

    /**
     * Independent acceptance: never by the agent that did the work, and never without evidence. A rejection returns the
     * task to its assignee.
     */
    @Transactional
    public void review(Caller caller, String reviewer, UUID taskId, boolean approve, String note) {
        Task task = locked(taskId);
        if (task.status() != TaskStatus.IN_REVIEW && task.status() != TaskStatus.TESTING) {
            throw ApiException.conflict("invalid_state", "The task is not in review");
        }
        boolean allowed = caller.owner() ? Caller.OWNER.equals(reviewer) : caller.mayActAs(reviewer);
        if (!allowed || reviewer.equals(task.assigneeId())) {
            throw ApiException.forbidden("not_independent", "Work is reviewed by someone else");
        }
        Run last = runs.forTask(taskId).stream().filter(r -> "SUCCEEDED".equals(r.state())).reduce((a, b) -> b).orElse(null);
        if (!caller.owner() && last != null && last.principalId().equals(caller.id())) {
            throw ApiException.forbidden("not_independent", "The runtime that did the work cannot review it");
        }
        if (approve && task.risk() != Risk.NONE && !caller.owner()) {
            throw ApiException.forbidden("owner_review_required", "Risk-classed work is accepted by the owner");
        }
        if (approve && (last == null || last.evidence().isEmpty())) {
            throw ApiException.conflict("evidence_missing", "A report without evidence is not accepted");
        }
        tasks.addReview(new Review(UUID.randomUUID(), taskId, last == null ? null : last.id(), reviewer,
                approve ? "APPROVED" : "REJECTED", text(note), clock.instant()));
        tasks.update(taskId, approve ? TaskStatus.ACCEPTED : TaskStatus.ASSIGNED, approve ? null : note, clock.instant());
        if (!approve) {
            requestApproval(task, task.assigneeId());
        }
        audit.record(reviewer, approve ? "task.accept" : "task.reject", taskId, "");
    }

    /** Turns a plan into PLANNED subtasks of {@code parentId}. Nothing starts until the owner assigns it. */
    @Transactional
    public List<Task> importPlan(UUID parentId, List<PlanStep> steps) {
        if (steps == null || steps.isEmpty() || steps.size() > MAX_CHILDREN) {
            throw ApiException.badRequest("invalid_plan", "A plan has 1 to 20 steps");
        }
        Map<String, UUID> created = new HashMap<>();
        for (PlanStep step : steps) {
            var task = insert(new NewTask(step.type(), step.title(), step.description(), step.acceptance(), null, null,
                    parentId, step.resources(), step.risk(), List.of()), Caller.OWNER);
            if (step.key() == null || created.put(step.key(), task.id()) != null) {
                throw ApiException.badRequest("invalid_plan", "Step keys must be present and unique");
            }
        }
        for (PlanStep step : steps) {
            for (String key : step.dependsOn() == null ? List.<String>of() : step.dependsOn()) {
                UUID upstream = created.get(key);
                if (upstream == null) {
                    throw ApiException.badRequest("invalid_plan", "Unknown step key");
                }
                depend(created.get(step.key()), upstream);
            }
            if (step.assigneeId() != null) {
                registry.require(step.assigneeId());
            }
        }
        return steps.stream().map(s -> tasks.get(created.get(s.key())).orElseThrow()).toList();
    }

    private Task locked(UUID id) {
        return tasks.lock(id).orElseThrow(() -> ApiException.notFound("Task"));
    }
}
