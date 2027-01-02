package com.zangar.beauty.salon.domain;

import java.math.BigDecimal;
import java.time.OffsetDateTime;
import java.util.UUID;

/**
 * A master who can take the chosen services. {@code nextSlot} is the earliest free start within the booking
 * window, or null when there is none; the rating is null without published reviews.
 */
public record BookableMaster(UUID id, String name, String photoUrl, BigDecimal ratingAverage, int ratingCount,
                             OffsetDateTime nextSlot) {}
