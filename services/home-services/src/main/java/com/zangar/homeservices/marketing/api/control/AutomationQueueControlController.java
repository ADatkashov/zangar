package com.zangar.homeservices.marketing.api.control;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;
import com.zangar.homeservices.marketing.application.AutomationModels.DeadLetter;
import com.zangar.homeservices.marketing.application.AutomationModels.FollowupTask;
import com.zangar.homeservices.marketing.application.AutomationModels.RunResult;
import com.zangar.homeservices.marketing.application.AutomationModels.RunView;
import com.zangar.homeservices.marketing.application.AutomationQueueService;
import com.zangar.homeservices.marketing.application.control.AutomationAdminService;

/** Control automation runs, dead letters and follow-up tasks. No consumer is identified anywhere. */
@RestController
class AutomationQueueControlController {
    private static final String BASE = "/api/v1/control/marketing/automations";
    private static final String MARKETING_READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'MARKETING_READ')";
    private static final String MARKETING_WRITE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'MARKETING_WRITE')";

    record CloseBody(@NotBlank String status) {}

    private final AutomationQueueService queue;
    private final AutomationAdminService admin;

    AutomationQueueControlController(AutomationQueueService queue, AutomationAdminService admin) {
        this.queue = queue;
        this.admin = admin;
    }

    @PostMapping(BASE + "/{id}/run")
    @PreAuthorize(MARKETING_WRITE)
    RunResult run(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id) {
        return admin.run(actor, id);
    }

    @GetMapping(BASE + "/{id}/runs")
    @PreAuthorize(MARKETING_READ)
    List<RunView> runs(@PathVariable UUID id) {
        return queue.runs(id);
    }

    @GetMapping(BASE + "/dead-letters")
    @PreAuthorize(MARKETING_READ)
    List<DeadLetter> deadLetters() {
        return queue.deadLetters();
    }

    @PostMapping(BASE + "/dead-letters/{jobId}/requeue")
    @PreAuthorize(MARKETING_WRITE)
    @ResponseStatus(HttpStatus.NO_CONTENT)
    void requeue(@AuthenticationPrincipal Jwt actor, @PathVariable UUID jobId) {
        admin.requeue(actor, jobId);
    }

    @GetMapping(BASE + "/tasks")
    @PreAuthorize(MARKETING_READ)
    List<FollowupTask> tasks(@RequestParam(defaultValue = "open") String status) {
        return queue.tasks(status);
    }

    @PostMapping(BASE + "/tasks/{taskId}/close")
    @PreAuthorize(MARKETING_WRITE)
    FollowupTask close(@AuthenticationPrincipal Jwt actor, @PathVariable UUID taskId, @Valid @RequestBody CloseBody b) {
        return admin.closeTask(actor, taskId, b.status());
    }
}
