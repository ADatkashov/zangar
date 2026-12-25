package com.zangar.homeservices.marketing.application;

import java.util.List;
import java.util.UUID;
import com.zangar.homeservices.marketing.domain.ExperimentRules.Variant;

/** Results of the experiment use cases; variants and analysis results are domain values. */
public final class ExperimentModels {
    private ExperimentModels() {}

    public record ExperimentView(UUID id, String key, String name, UUID campaignId, List<Variant> variants, int minSample, String status,
                                 String createdAt, String startedAt, String stoppedAt) {}
}
