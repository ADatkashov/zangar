package com.zangar.aitower.task.domain;

import java.time.Instant;
import java.util.UUID;

public record Review(UUID id, UUID taskId, UUID runId, String reviewer, String verdict, String note, Instant createdAt) {}
