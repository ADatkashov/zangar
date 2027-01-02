package com.zangar.aitower.task.domain;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

/** One attempt by one agent runtime. The lease token is never exposed to the owner API. */
public record Run(UUID id, UUID taskId, String agentId, UUID principalId, UUID leaseToken, Instant leaseUntil, String state,
                  boolean cancelRequested, String sessionId, String summary, List<String> evidence, String errorCode,
                  BigDecimal costUsd, String costBasis, Instant startedAt, Instant finishedAt) {

    public boolean live() {
        return "CLAIMED".equals(state) || "ACKNOWLEDGED".equals(state);
    }
}
