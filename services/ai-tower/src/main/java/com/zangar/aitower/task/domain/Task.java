package com.zangar.aitower.task.domain;

import com.zangar.aitower.governance.domain.Risk;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

public record Task(UUID id, long seq, TaskType type, String title, String description, String initiator, String assigneeId,
                   UUID parentId, int depth, int priority, String acceptance, List<String> resources, Risk risk,
                   TaskStatus status, String blocker, int attempts, Instant notBefore, Instant createdAt, Instant updatedAt) {}
