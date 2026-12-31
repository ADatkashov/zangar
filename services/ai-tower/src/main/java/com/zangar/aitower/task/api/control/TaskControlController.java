package com.zangar.aitower.task.api.control;

import com.zangar.aitower.security.Caller;
import com.zangar.aitower.task.application.TaskService;
import com.zangar.aitower.task.domain.Review;
import com.zangar.aitower.task.domain.Run;
import com.zangar.aitower.task.domain.Task;
import com.zangar.aitower.task.domain.TaskStatus;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/control/tasks")
public class TaskControlController {
    record Assign(String agentId) {}

    record Move(TaskStatus status, String reason) {}

    record Priority(int priority) {}

    record Depend(UUID dependsOn) {}

    record ReviewRequest(boolean approve, String note) {}

    record Plan(List<TaskService.PlanStep> steps) {}

    /** A run without its lease token. */
    record RunView(UUID id, String agentId, String state, String sessionId, String summary, List<String> evidence,
                   String errorCode, BigDecimal costUsd, String costBasis, Instant startedAt, Instant finishedAt) {
        static RunView of(Run r) {
            return new RunView(r.id(), r.agentId(), r.state(), r.sessionId(), r.summary(), r.evidence(), r.errorCode(),
                    r.costUsd(), r.costBasis(), r.startedAt(), r.finishedAt());
        }
    }

    record Details(Task task, List<UUID> dependsOn, List<RunView> runs, List<Review> reviews) {}

    private final TaskService tasks;

    TaskControlController(TaskService tasks) {
        this.tasks = tasks;
    }

    @GetMapping
    List<Task> list() {
        return tasks.list();
    }

    @GetMapping("/{id}")
    Details details(@PathVariable UUID id) {
        var d = tasks.details(id);
        return new Details(d.task(), d.dependsOn(), d.runs().stream().map(RunView::of).toList(), d.reviews());
    }

    @PostMapping
    Task create(@RequestBody TaskService.NewTask request) {
        return tasks.create(request);
    }

    @PostMapping("/{id}/assign")
    void assign(@PathVariable UUID id, @RequestBody Assign request) {
        tasks.assign(id, request.agentId());
    }

    @PostMapping("/{id}/move")
    void move(@PathVariable UUID id, @RequestBody Move request) {
        tasks.move(id, request.status(), request.reason());
    }

    @PostMapping("/{id}/priority")
    void priority(@PathVariable UUID id, @RequestBody Priority request) {
        tasks.prioritise(id, request.priority());
    }

    @PostMapping("/{id}/dependencies")
    void depend(@PathVariable UUID id, @RequestBody Depend request) {
        tasks.addDependency(id, request.dependsOn());
    }

    @PostMapping("/{id}/cancel")
    void cancel(@PathVariable UUID id) {
        tasks.cancel(id);
    }

    @PostMapping("/{id}/review")
    void review(@AuthenticationPrincipal Caller caller, @PathVariable UUID id, @RequestBody ReviewRequest request) {
        tasks.review(caller, Caller.OWNER, id, request.approve(), request.note());
    }

    @PostMapping("/{id}/plan")
    List<Task> plan(@PathVariable UUID id, @RequestBody Plan request) {
        return tasks.importPlan(id, request.steps());
    }
}
