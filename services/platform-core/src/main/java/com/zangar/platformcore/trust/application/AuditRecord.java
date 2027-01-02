package com.zangar.platformcore.trust.application;

import java.time.Instant;
import java.util.UUID;

/** One record of the central audit. {@code id} and {@code recordedAt} are null until it is stored. */
public record AuditRecord(Long id, String domain, String shard, String sourceEventId, String type, Instant occurredAt,
        Instant recordedAt, String actor, String actorRole, String action, String resourceType, String resourceId,
        UUID cityId, String correlationId, String result, String reasonCode, String severity) { }
