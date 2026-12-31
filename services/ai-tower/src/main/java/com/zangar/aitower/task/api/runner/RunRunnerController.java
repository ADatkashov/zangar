package com.zangar.aitower.task.api.runner;

import com.zangar.aitower.registry.application.RegistryService;
import com.zangar.aitower.security.Caller;
import com.zangar.aitower.task.application.SchedulerService;
import com.zangar.aitower.task.application.TaskService;
import java.util.Map;
import java.util.UUID;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/runner")
public class RunRunnerController {
    record Heartbeat(String runtimes) {}

    record Ack(UUID leaseToken, String sessionId) {}

    record Lease(UUID leaseToken) {}

    record Finish(UUID leaseToken, SchedulerService.Outcome outcome) {}

    record ReviewRequest(boolean approve, String note) {}

    private final SchedulerService scheduler;
    private final RegistryService registry;
    private final TaskService tasks;

    RunRunnerController(SchedulerService scheduler, RegistryService registry, TaskService tasks) {
        this.scheduler = scheduler;
        this.registry = registry;
        this.tasks = tasks;
    }

    @PostMapping("/heartbeat")
    void heartbeat(@AuthenticationPrincipal Caller caller, @RequestBody Heartbeat request) {
        registry.heartbeat(caller, request.runtimes());
    }

    @PostMapping("/claim")
    ResponseEntity<SchedulerService.Assignment> claim(@AuthenticationPrincipal Caller caller) {
        registry.heartbeat(caller, null);
        return scheduler.claim(caller).map(ResponseEntity::ok).orElseGet(() -> ResponseEntity.noContent().build());
    }

    @PostMapping("/runs/{id}/ack")
    void acknowledge(@AuthenticationPrincipal Caller caller, @PathVariable UUID id, @RequestBody Ack request) {
        scheduler.acknowledge(caller, id, request.leaseToken(), request.sessionId());
    }

    @PostMapping("/runs/{id}/heartbeat")
    Map<String, Boolean> runHeartbeat(@AuthenticationPrincipal Caller caller, @PathVariable UUID id,
                                      @RequestBody Lease request) {
        registry.heartbeat(caller, null);
        return Map.of("cancel", scheduler.heartbeat(caller, id, request.leaseToken()));
    }

    @PostMapping("/runs/{id}/finish")
    void finish(@AuthenticationPrincipal Caller caller, @PathVariable UUID id, @RequestBody Finish request) {
        scheduler.finish(caller, id, request.leaseToken(), request.outcome());
    }

    @PostMapping("/agents/{agentId}/tasks/{taskId}/review")
    void review(@AuthenticationPrincipal Caller caller, @PathVariable String agentId, @PathVariable UUID taskId,
                @RequestBody ReviewRequest request) {
        tasks.review(caller, agentId, taskId, request.approve(), request.note());
    }
}
