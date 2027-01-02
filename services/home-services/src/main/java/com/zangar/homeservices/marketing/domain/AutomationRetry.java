package com.zangar.homeservices.marketing.domain;

import java.time.Duration;

/** Bounded retry with exponential backoff; after the last attempt a job goes to the dead-letter list. */
public final class AutomationRetry {
    public static final int MAX_ATTEMPTS = 5;
    private static final Duration FIRST = Duration.ofMinutes(5);
    /** A postponed job that could not act for this long after it was due is dropped: a late reminder is worse than none. */
    public static final Duration EXPIRY = Duration.ofDays(14);

    private AutomationRetry() {}

    /** Wait after the failed attempt number {@code attempt} (1-based). */
    public static Duration backoff(int attempt) {
        return FIRST.multipliedBy(1L << Math.min(Math.max(attempt, 1) - 1, MAX_ATTEMPTS));
    }
}
