package com.zangar.beauty.promo.domain;

import java.time.OffsetDateTime;
import java.util.UUID;

/** A salon's own promo code with its usage. No client identity. */
public record PromoCodeView(UUID id, String code, String kind, long value, String audienceRule, long minOrderTenge,
                            Long maxDiscountTenge, OffsetDateTime startsAt, OffsetDateTime endsAt, Integer totalLimit,
                            int perUserLimit, Long budgetTenge, long reservedTenge, long spentTenge, String funding,
                            boolean active, long liveRedemptions, OffsetDateTime createdAt) {}
