package com.zangar.homeservices.marketing.domain;

import java.util.Set;

/** The partner acquisition funnel: which manual stage changes are allowed and what platform data suggests. */
public final class PartnerFunnel {
    private PartnerFunnel() {}

    /** Declaration order is the funnel order; LOST is outside it. */
    public enum Stage { NEW_LEAD, CONTACTED, INTERESTED, REGISTERED, ONBOARDING, ACTIVE, RETAINED, LOST }

    private static final Set<String> IN_REVIEW = Set.of("SUBMITTED", "UNDER_REVIEW", "APPROVED", "ACTIVE");

    /**
     * Forward to any later stage, one step back to correct a mistake, LOST from anywhere; a lost lead is reopened only as
     * NEW_LEAD or CONTACTED.
     */
    public static boolean canMove(Stage from, Stage to) {
        if (from == to) return false;
        if (to == Stage.LOST) return true;
        if (from == Stage.LOST) return to == Stage.NEW_LEAD || to == Stage.CONTACTED;
        return to.ordinal() > from.ordinal() || to.ordinal() == from.ordinal() - 1;
    }

    /**
     * Stage that the platform's own records support, or null when they say nothing. RETAINED is never suggested: there is
     * no agreed definition of a retained partner.
     */
    public static Stage suggest(String applicationStatus, boolean partnerExists, boolean hasService, boolean hasCompletedOrder) {
        if (hasCompletedOrder) return Stage.ACTIVE;
        if (hasService || partnerExists || (applicationStatus != null && IN_REVIEW.contains(applicationStatus))) return Stage.ONBOARDING;
        return "DRAFT".equals(applicationStatus) ? Stage.REGISTERED : null;
    }
}
