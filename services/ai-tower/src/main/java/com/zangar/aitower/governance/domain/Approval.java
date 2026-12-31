package com.zangar.aitower.governance.domain;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

public record Approval(UUID id, UUID taskId, String operation, String paramsHash, BigDecimal limitUsd, String status,
                       Instant requestedAt, Instant decidedAt, Instant expiresAt, String note) {}
