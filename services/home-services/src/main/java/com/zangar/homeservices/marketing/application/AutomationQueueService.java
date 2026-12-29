package com.zangar.homeservices.marketing.application;

import com.zangar.homeservices.web.ApiException;
import java.time.Clock;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import com.zangar.homeservices.marketing.application.AutomationModels.DeadLetter;
import com.zangar.homeservices.marketing.application.AutomationModels.FollowupTask;
import com.zangar.homeservices.marketing.application.AutomationModels.RunView;
import com.zangar.homeservices.marketing.infrastructure.AutomationJobRepository;

/** Run history, dead letters and the operators' follow-up tasks. */
@Service
public class AutomationQueueService {
    private final AutomationJobRepository jobs;
    private final Clock clock;

    AutomationQueueService(AutomationJobRepository jobs, Clock clock) {
        this.jobs = jobs;
        this.clock = clock;
    }

    public List<RunView> runs(UUID automationId) {
        return jobs.runs(automationId);
    }

    public List<DeadLetter> deadLetters() {
        return jobs.deadLetters();
    }

    @Transactional
    public void requeue(UUID jobId) {
        if (jobs.requeue(jobId, OffsetDateTime.now(clock)) == 0) {
            throw new ApiException(HttpStatus.NOT_FOUND, "dead_letter_not_found", "Dead letter not found");
        }
    }

    public List<FollowupTask> tasks(String status) {
        if (!List.of("open", "done", "dismissed").contains(status)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_status", "Unknown task status");
        }
        return jobs.tasks(status);
    }

    @Transactional
    public FollowupTask close(String actor, UUID taskId, String status) {
        if (!List.of("done", "dismissed").contains(status)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_status", "A task closes as done or dismissed");
        }
        if (jobs.closeTask(taskId, status, actor) == 0) {
            throw jobs.task(taskId).isPresent() ? new ApiException(HttpStatus.CONFLICT, "invalid_state", "The task is already closed")
                    : new ApiException(HttpStatus.NOT_FOUND, "task_not_found", "Task not found");
        }
        return jobs.task(taskId).orElseThrow();
    }
}
