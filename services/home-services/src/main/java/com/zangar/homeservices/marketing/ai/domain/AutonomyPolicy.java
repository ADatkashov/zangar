package com.zangar.homeservices.marketing.ai.domain;

import java.time.Instant;
import java.util.Set;

/**
 * Deterministic policy engine for AI actions (levels 0-4). The model never decides its own authority: every proposed action is
 * classified by backend code and checked against owner-configured limits. Defaults are the safest: level 2, no external operations.
 */
public final class AutonomyPolicy {
    private AutonomyPolicy() {}

    public enum Kind { READ, ADVICE, DRAFT, INTERNAL_CHANGE, EXTERNAL_SPEND }

    public enum Verdict { EXECUTE, REQUIRES_APPROVAL, DENY }

    public record Limits(int level, boolean emergencyStop, boolean externalOpsEnabled, boolean autopilotEnabled,
                         long maxDailySpendTenge, long maxTotalSpendTenge, long maxSingleChangeTenge, int maxBudgetChangePercent,
                         Set<String> autopilotActions, Instant permissionExpiresAt) {
        public static Limits safeDefaults() {
            return new Limits(2, false, false, false, 0, 0, 0, 0, Set.of(), null);
        }
    }

    /** {@code spendTenge} is the maximum the action can spend; {@code spentTodayTenge}/{@code spentTotalTenge} are the registered totals. */
    public record Action(String type, Kind kind, long spendTenge, int budgetChangePercent, long spentTodayTenge, long spentTotalTenge) {}

    public record Decision(Verdict verdict, String reason) {}

    public static Decision decide(Limits l, Action a, Instant now) {
        if (a.spendTenge() < 0 || a.budgetChangePercent() < 0) return deny("invalid_action");
        if (l.emergencyStop() && a.kind() != Kind.READ) return deny("emergency_stop");
        return switch (a.kind()) {
            case READ -> new Decision(Verdict.EXECUTE, "read");
            case ADVICE -> l.level() >= 1 ? new Decision(Verdict.EXECUTE, "advice") : deny("level_0_read_only");
            case DRAFT -> l.level() >= 2 ? new Decision(Verdict.EXECUTE, "draft") : deny("level_below_draft");
            case INTERNAL_CHANGE, EXTERNAL_SPEND -> change(l, a, now);
        };
    }

    private static Decision change(Limits l, Action a, Instant now) {
        if (l.level() < 3) return deny("level_below_approval");
        if (a.kind() == Kind.EXTERNAL_SPEND && !l.externalOpsEnabled()) return deny("external_ops_disabled");
        if (a.kind() == Kind.EXTERNAL_SPEND) {
            // hard ceilings apply even to approval requests: a request beyond owner limits is never proposed
            if (a.spentTotalTenge() + a.spendTenge() > l.maxTotalSpendTenge()) return deny("total_limit");
            if (a.spentTodayTenge() + a.spendTenge() > l.maxDailySpendTenge()) return deny("daily_limit");
        }
        boolean autopilot = l.level() >= 4 && l.autopilotEnabled()
                && l.autopilotActions().contains(a.type())
                && l.permissionExpiresAt() != null && now.isBefore(l.permissionExpiresAt())
                && a.spendTenge() <= l.maxSingleChangeTenge()
                && a.budgetChangePercent() <= l.maxBudgetChangePercent();
        return autopilot ? new Decision(Verdict.EXECUTE, "autopilot_within_policy")
                : new Decision(Verdict.REQUIRES_APPROVAL, "approval_required");
    }

    private static Decision deny(String reason) {
        return new Decision(Verdict.DENY, reason);
    }
}
