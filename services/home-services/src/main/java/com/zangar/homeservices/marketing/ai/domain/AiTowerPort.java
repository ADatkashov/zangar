package com.zangar.homeservices.marketing.ai.domain;

import java.util.Optional;
import java.util.UUID;

/**
 * AI Tower: where an already authorised agent task is executed. Callers check the agent's allow-list, the autonomy policy, the
 * emergency stop and the cost limit before {@link #submit}; an implementation only produces text and has no business tools.
 */
public interface AiTowerPort {
    /** {@code system} and {@code user} follow the rules of {@link AiProvider.Request}; {@code brief} is already redacted. */
    record Task(UUID id, String agent, String action, String promptId, int promptVersion, String system, String user, String brief,
                boolean requiresApproval, boolean injectionSuspected, String requestedBy, String createdAt) {}

    /** {@code reply} is null when the task failed. */
    record Result(Task task, AiProvider.Result reply, String failureCode) {}

    void submit(Task task);

    /** Empty while the task is running, or when it is unknown to this adapter. */
    Optional<Result> result(UUID taskId);
}
