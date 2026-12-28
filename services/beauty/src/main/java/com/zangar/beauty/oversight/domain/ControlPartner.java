package com.zangar.beauty.oversight.domain;

import java.time.OffsetDateTime;
import java.util.UUID;

/** A salon as Control sees it. suspended is moderation; active is the tenant switch. */
public record ControlPartner(
        UUID id, String name, String city, String addressText, String timezone, boolean active, boolean suspended,
        OffsetDateTime suspendedAt, String suspensionReason, int specialists, int services, OffsetDateTime createdAt) {}
