package com.zangar.beauty.operators.domain;

import java.time.OffsetDateTime;
import java.util.Map;

/** One audited Control write. before and after hold only changed non-personal flags. */
public record AuditEntry(long id, String actorSubject, String actorRole, String action, String targetType, String targetId,
                         Map<String, Object> before, Map<String, Object> after, String reason, OffsetDateTime createdAt) {}
