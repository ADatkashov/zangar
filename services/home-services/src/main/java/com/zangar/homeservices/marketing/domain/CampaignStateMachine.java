package com.zangar.homeservices.marketing.domain;

import java.util.Map;
import java.util.Set;

/**
 * Campaign lifecycle: DRAFT -> SCHEDULED -> ACTIVE <-> PAUSED -> COMPLETED -> ARCHIVED, plus CANCELLED and FAILED (launch
 * error) which can only be archived. Approval is a separate axis ({@code approval_status}); a campaign needs it before it is
 * scheduled. Pure and side-effect free.
 */
public final class CampaignStateMachine {
    private CampaignStateMachine() {}

    public record Transition(Set<String> from, String to, boolean needsApproval) {}

    private static final Map<String, Transition> ACTIONS = Map.of(
            "schedule", new Transition(Set.of("DRAFT"), "SCHEDULED", true),
            "launch", new Transition(Set.of("SCHEDULED"), "ACTIVE", true),
            "pause", new Transition(Set.of("ACTIVE"), "PAUSED", false),
            "resume", new Transition(Set.of("PAUSED"), "ACTIVE", true),
            "complete", new Transition(Set.of("ACTIVE", "PAUSED"), "COMPLETED", false),
            "cancel", new Transition(Set.of("DRAFT", "SCHEDULED", "PAUSED"), "CANCELLED", false),
            "fail", new Transition(Set.of("SCHEDULED"), "FAILED", false),
            "archive", new Transition(Set.of("COMPLETED", "CANCELLED", "FAILED"), "ARCHIVED", false));

    public static Set<String> actions() {
        return ACTIONS.keySet();
    }

    /** Target status for {@code action} from {@code status}, or throws {@link IllegalStateException}. */
    public static String next(String status, String action, String approvalStatus) {
        Transition t = ACTIONS.get(action);
        if (t == null) {
            throw new IllegalArgumentException("Unknown campaign action");
        }
        if (!t.from().contains(status)) {
            throw new IllegalStateException("Action " + action + " is not allowed from " + status);
        }
        if (t.needsApproval() && !"approved".equals(approvalStatus)) {
            throw new IllegalStateException("Campaign is not approved");
        }
        return t.to();
    }

    /** Statuses in which the campaign content may still be edited. */
    public static boolean editable(String status) {
        return "DRAFT".equals(status);
    }
}
