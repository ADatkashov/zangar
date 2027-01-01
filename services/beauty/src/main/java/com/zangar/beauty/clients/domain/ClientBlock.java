package com.zangar.beauty.clients.domain;

import java.time.OffsetDateTime;

/** A Control block of a client. The reason is for operators only and is never shown to the blocked person. */
public record ClientBlock(String subject, String reason, OffsetDateTime blockedAt, String blockedBy) {}
