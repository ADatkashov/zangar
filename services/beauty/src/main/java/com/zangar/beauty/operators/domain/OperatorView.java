package com.zangar.beauty.operators.domain;

import java.time.OffsetDateTime;

public record OperatorView(String subject, String displayName, String role, boolean active, String invitedBy,
                           OffsetDateTime createdAt, OffsetDateTime updatedAt, OffsetDateTime deactivatedAt) {}
