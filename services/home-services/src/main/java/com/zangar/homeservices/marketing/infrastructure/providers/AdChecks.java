package com.zangar.homeservices.marketing.infrastructure.providers;

import com.zangar.homeservices.marketing.domain.providers.AdProvider.AdDraft;
import com.zangar.homeservices.marketing.domain.providers.AdProvider.DraftSource;
import com.zangar.homeservices.marketing.domain.providers.AdProvider.SampleReport;
import java.util.ArrayList;
import java.util.List;

/** What every adapter, mock or live, requires of a draft. */
final class AdChecks {
    static final SampleReport SAMPLE = new SampleReport(true, "MOCK SAMPLE - invented figures, not campaign data", 1000, 40, 3);

    private AdChecks() {}

    static List<String> problems(AdDraft draft) {
        DraftSource s = draft.source();
        List<String> problems = new ArrayList<>();
        if (!s.approved()) problems.add("campaign_not_approved");
        if (s.cities().isEmpty()) problems.add("city_missing");
        if (s.startsAt() == null || s.endsAt() == null) problems.add("period_missing");
        if (s.budgetTotalTenge() <= 0) problems.add("budget_zero");
        if (s.headline() == null) problems.add("headline_missing");
        if (s.body() == null) problems.add("body_missing");
        return problems;
    }
}
