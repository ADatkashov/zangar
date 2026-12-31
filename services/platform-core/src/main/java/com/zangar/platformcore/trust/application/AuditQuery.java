package com.zangar.platformcore.trust.application;

import java.time.Instant;
import java.util.UUID;

/** Filters of a read; a null field does not filter. */
public record AuditQuery(String domain, String shard, String type, String severity, String result, String actor,
        String resourceType, String resourceId, UUID cityId, Instant from, Instant to, Long beforeId) { }
