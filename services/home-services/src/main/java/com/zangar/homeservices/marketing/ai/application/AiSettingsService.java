package com.zangar.homeservices.marketing.ai.application;

import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import com.zangar.homeservices.marketing.ai.domain.AiBudget;
import com.zangar.homeservices.marketing.ai.domain.AiPricing;
import com.zangar.homeservices.marketing.ai.domain.AiProvider;
import com.zangar.homeservices.web.ApiException;
import org.springframework.stereotype.Service;
import com.zangar.homeservices.marketing.ai.application.AiModels.Settings;
import com.zangar.homeservices.marketing.ai.application.AiModels.SettingsInput;
import com.zangar.homeservices.marketing.ai.application.AiModels.Usage;
import com.zangar.homeservices.marketing.ai.domain.AiSettingsPolicy;
import com.zangar.homeservices.marketing.ai.infrastructure.AiAssistantRepository;

/** The owner's AI limits and this month's usage. */
@Service
public class AiSettingsService {
    private final AiAssistantRepository repository;

    private final AiPricing pricing;

    AiSettingsService(AiAssistantRepository repository, AiPricing pricing) {
        this.pricing = pricing;
        this.repository = repository;
    }

    public Settings settings() {
        return repository.settings();
    }

    public Settings updateSettings(String actor, SettingsInput in) {
        AiSettingsPolicy.validate(in.autonomyLevel(), in.externalOpsEnabled(), in.autopilotEnabled(), in.monthlyLimitMicroUsd(),
                in.maxDailySpendTenge(), in.maxTotalSpendTenge());
        repository.updateSettings(in, actor);
        return settings();
    }

    /** Refuses a new provider call when the owner's monthly limit is used up. A limit of 0 admits only the free mock. */
    public void requireBudget() {
        Usage u = usage();
        if (u.monthLimitMicroUsd() > 0 && !AiBudget.fits(u.monthLimitMicroUsd(), u.monthMicroUsd(), 0)) {
            throw new ApiException(HttpStatus.TOO_MANY_REQUESTS, "ai_budget_exhausted", "The monthly AI budget is used up");
        }
    }

    /** Appends the usage of one stored run. */
    public void recordUsage(UUID runId, AiProvider.Result r) {
        long cost = AiBudget.costFor(pricing.prices(), r.model(), r.inputTokens(), r.outputTokens());
        repository.insertUsage(runId, r.provider(), r.model(), r.inputTokens(), r.outputTokens(), cost);
    }

    public Usage usage() {
        OffsetDateTime from = monthStart();
        long cost = repository.costSince(from);
        long total = repository.runsSince(from);
        long mock = repository.mockRunsSince(from);
        return new Usage(cost, settings().monthlyLimitMicroUsd(), total, mock);
    }

    private static OffsetDateTime monthStart() {
        return OffsetDateTime.now(ZoneOffset.UTC).withDayOfMonth(1).toLocalDate().atStartOfDay().atOffset(ZoneOffset.UTC);
    }
}
