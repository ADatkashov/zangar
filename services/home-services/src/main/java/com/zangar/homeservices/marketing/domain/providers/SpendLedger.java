package com.zangar.homeservices.marketing.domain.providers;

/**
 * Money already committed to a paid provider in the current month, per bucket. A reservation is made before the call and is
 * durable at once, so two instances cannot both spend the last of a limit.
 */
public interface SpendLedger {
    /** Books {@code units} if the month total stays within {@code monthlyLimit}. A limit of 0 allows nothing. */
    boolean reserve(String bucket, long units, long monthlyLimit);

    /** Corrects a reservation once the real cost is known; negative returns money. */
    void adjust(String bucket, long delta);
}
