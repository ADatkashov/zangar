package com.zangar.homeservices.marketing.domain;

import java.util.ArrayList;
import java.util.List;

/** What stands between a paid campaign and real spend. Pure: money is integer tenge and a missing limit is 0. */
public final class SpendRules {
    private SpendRules() {}

    /** One applicable limit and what is already spent against it. */
    public record Line(String scope, String key, long limitTenge, long actualTenge) {}

    public record Blocker(String code, String message) {}

    /**
     * @param campaignBudget   the campaign's own budget, the most that was ever confirmed
     * @param campaignSpent    all-time spend of the campaign
     * @param confirmed        the owner confirmed exactly this version of the campaign
     */
    public record Facts(boolean adsPaidEnabled, long campaignBudget, long campaignSpent, boolean hasCities, boolean confirmed,
                        List<Line> limits) {}

    public static List<Blocker> blockers(Facts f) {
        List<Blocker> out = new ArrayList<>();
        if (!f.adsPaidEnabled()) out.add(new Blocker("paid_ads_disabled", "Paid advertising is switched off"));
        if (!f.hasCities()) out.add(new Blocker("city_required", "A paid campaign must name its cities"));
        if (f.campaignBudget() <= 0) out.add(new Blocker("budget_zero", "The campaign budget is 0 KZT"));
        else if (f.campaignSpent() >= f.campaignBudget()) out.add(new Blocker("budget_exhausted", "The campaign budget is spent"));
        for (Line line : f.limits()) {
            String name = line.scope() + (line.key().isEmpty() || "campaign".equals(line.scope()) ? "" : " " + line.key());
            if (line.limitTenge() <= 0) out.add(new Blocker("budget_zero", "The " + name + " budget is 0 KZT"));
            else if (line.actualTenge() >= line.limitTenge()) out.add(new Blocker("budget_exhausted", "The " + name + " budget is spent"));
        }
        if (!f.confirmed()) out.add(new Blocker("spend_not_confirmed", "The owner has not confirmed the spend of this campaign version"));
        return out;
    }
}
