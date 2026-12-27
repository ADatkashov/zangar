package com.zangar.homeservices.marketing.ai.domain;

import java.util.Map;

/** Token pricing and limit arithmetic in integer micro-USD (1 USD = 1_000_000). Estimates are kept apart from actual usage. */
public final class AiBudget {
    private AiBudget() {}

    /** Price per one million tokens, micro-USD. Loaded from an updatable price list, never hardcoded in logic. */
    public record Price(long inputPerMillion, long outputPerMillion) {}

    public static long cost(Price p, long inputTokens, long outputTokens) {
        // ceil so the platform never under-reports spend
        return ceilDiv(Math.multiplyExact(inputTokens, p.inputPerMillion()) + Math.multiplyExact(outputTokens, p.outputPerMillion()), 1_000_000L);
    }

    public static long costFor(Map<String, Price> prices, String model, long in, long out) {
        Price p = prices.get(model);
        if (p == null) throw new IllegalArgumentException("No price for model");
        return cost(p, in, out);
    }

    /** True when {@code used + estimate} fits in {@code limit}; a limit of 0 means "no AI spend allowed". */
    public static boolean fits(long limitMicro, long usedMicro, long estimateMicro) {
        return usedMicro + estimateMicro <= limitMicro;
    }

    private static long ceilDiv(long a, long b) {
        return (a + b - 1) / b;
    }
}
