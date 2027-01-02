package com.zangar.beauty.partner.domain;

import java.time.OffsetDateTime;
import java.util.UUID;

/** The only response that ever carries the code. */
public record InviteView(UUID specialistId, String code, OffsetDateTime expiresAt) {}
