package com.zangar.homeservices.payments.domain;

/** Platform commission arithmetic in whole tenge (ADR 013). */
public final class Commission {
    private Commission() {}

    /** Platform commission for an intent: bps of the order amount, half-up to whole tenge. */
    public static int commissionFor(int amountTenge, int commissionBps) {
        return (int) (((long) amountTenge * commissionBps + 5_000) / 10_000);
    }

    /**
     * Commission given back when {@code amount} is refunded out of {@code before} still retained. Computed as a difference of
     * the two rounded commissions so partial refunds never drift. {@code bps == null} (legacy intent) reverses nothing.
     */
    public static int reversal(int before, int amount, Integer bps) {
        return bps == null ? 0 : commissionFor(before, bps) - commissionFor(before - amount, bps);
    }
}
