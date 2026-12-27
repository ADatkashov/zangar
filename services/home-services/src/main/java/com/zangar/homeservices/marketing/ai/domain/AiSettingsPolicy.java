package com.zangar.homeservices.marketing.ai.domain;

import com.zangar.homeservices.web.ApiException;
import org.springframework.http.HttpStatus;

/** Consistency rules of the owner's AI settings: more autonomy is required for each riskier capability. */
public final class AiSettingsPolicy {
    private AiSettingsPolicy() {}

    public static void validate(int autonomyLevel, boolean externalOpsEnabled, boolean autopilotEnabled, long monthlyLimitMicroUsd,
                                long maxDailySpendTenge, long maxTotalSpendTenge) {
        if (autonomyLevel < 0 || autonomyLevel > 4) throw invalid("invalid_autonomy_level");
        if (monthlyLimitMicroUsd < 0 || maxDailySpendTenge < 0 || maxTotalSpendTenge < 0) throw invalid("invalid_limit");
        if (maxDailySpendTenge > maxTotalSpendTenge && maxTotalSpendTenge > 0) throw invalid("daily_exceeds_total");
        if (autonomyLevel < 3 && (externalOpsEnabled || autopilotEnabled)) throw invalid("external_ops_need_level_3");
        if (autonomyLevel < 4 && autopilotEnabled) throw invalid("autopilot_needs_level_4");
    }

    private static ApiException invalid(String code) {
        return new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, code, "Invalid AI settings");
    }
}
