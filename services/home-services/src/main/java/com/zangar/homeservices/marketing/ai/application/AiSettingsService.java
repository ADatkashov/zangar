package com.zangar.homeservices.marketing.ai.application;

import java.time.OffsetDateTime;
import java.time.ZoneOffset;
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

    AiSettingsService(AiAssistantRepository repository) {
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
