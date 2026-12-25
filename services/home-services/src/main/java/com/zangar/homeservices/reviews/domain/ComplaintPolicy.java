package com.zangar.homeservices.reviews.domain;

import java.util.Map;
import java.util.Set;

/** How urgent a complaint is follows from its reason. */
public final class ComplaintPolicy {
    private ComplaintPolicy() {}

    private static final Map<String, String> PRIORITY = Map.of("inaccurate", "high", "abusive", "high", "extortion", "high",
            "not_real", "medium", "other", "medium", "not_order", "low");

    public static Set<String> reasons() { return PRIORITY.keySet(); }

    public static String priority(String reason) { return PRIORITY.get(reason); }
}
