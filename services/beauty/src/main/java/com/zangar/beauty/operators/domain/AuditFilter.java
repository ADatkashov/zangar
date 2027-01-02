package com.zangar.beauty.operators.domain;

import java.time.OffsetDateTime;

/** Optional filters of the audit log; null means "any". */
public record AuditFilter(String actor, String action, String targetType, String targetId,
                          OffsetDateTime from, OffsetDateTime to) {}
