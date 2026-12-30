package com.zangar.beauty.appointment.domain;

import java.time.OffsetDateTime;

/**
 * What the consumer may still do with one booking. {@code until} is the last moment (exclusive) for a confirmed
 * visit; null when no time limit applies (an unanswered request, or a status that cannot be changed).
 */
public record CancellationPolicy(boolean cancellable, boolean reschedulable, OffsetDateTime until) {}
