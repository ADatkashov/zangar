package com.zangar.homeservices.orderchat.domain;

import java.time.Duration;
import java.util.Set;

/** When the client and the specialist of an order may write to each other. Reading stays possible afterwards. */
public final class ChatRules {
    private ChatRules() {}

    public static final Set<String> OPEN_STATUSES = Set.of("assigned", "accepted", "en_route", "arrived", "in_progress");
    /** A conversation about one visit; these bounds stop a script, not a person. */
    public static final int MAX_MESSAGES = 500;
    public static final int MAX_PER_WINDOW = 20;
    public static final Duration WINDOW = Duration.ofMinutes(1);
    public static final int PAGE = 50;
    public static final int MAX_PAGE = 100;

    /** Why the caller cannot write now, or null when they can. */
    public static String closedReason(String status, boolean assigned) {
        if (OPEN_STATUSES.contains(status)) return assigned ? null : "no_specialist";
        return switch (status) {
            case "completed", "cancelled", "declined" -> status;
            default -> "no_specialist";
        };
    }
}
