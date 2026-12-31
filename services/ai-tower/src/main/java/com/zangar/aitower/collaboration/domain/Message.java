package com.zangar.aitower.collaboration.domain;

import java.time.Instant;
import java.util.UUID;

public record Message(UUID id, String sender, String recipient, String type, int priority, String subject, String body,
                      UUID taskId, UUID replyTo, int threadDepth, String status, Instant createdAt, Instant deliveredAt,
                      Instant acknowledgedAt) {}
