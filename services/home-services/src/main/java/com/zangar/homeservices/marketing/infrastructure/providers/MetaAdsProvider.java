package com.zangar.homeservices.marketing.infrastructure.providers;

import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import tools.jackson.databind.JsonNode;

/** Meta Marketing API: campaigns are created PAUSED and without a budget. */
final class MetaAdsProvider extends HttpAdProvider {
    private final AdProperties.Meta config;

    MetaAdsProvider(AdProperties.Meta config) {
        super("meta_ads", "Meta Ads", "meta_ads");
        this.config = config;
    }

    @Override
    public String createPaused(AdDraft draft) throws AdCallFailed {
        String body = json(Map.of("name", draft.source().name(), "objective", "OUTCOME_TRAFFIC", "status", "PAUSED",
                "special_ad_categories", List.of()));
        return required(call(account() + "/campaigns", headers(), body, true).path("id"), true);
    }

    @Override
    public CostReport costReport(LocalDate from, LocalDate to) throws AdCallFailed {
        String range = encode("{\"since\":\"" + from + "\",\"until\":\"" + to + "\"}");
        JsonNode row = call(account() + "/insights?fields=spend,impressions,clicks&time_range=" + range, headers(), null, false)
                .path("data").path(0);
        return new CostReport(row.path("spend").asString("0"), row.path("impressions").asLong(0), row.path("clicks").asLong(0));
    }

    private String account() {
        return config.baseUrl() + "/act_" + encode(config.adAccountId());
    }

    private Map<String, String> headers() {
        return Map.of("Authorization", "Bearer " + config.accessToken(), "Content-Type", "application/json");
    }
}
