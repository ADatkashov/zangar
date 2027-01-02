package com.zangar.homeservices.marketing.infrastructure.providers;

import java.time.LocalDate;
import java.util.Map;
import tools.jackson.databind.JsonNode;

/** TikTok Marketing API: campaigns are created with operation status DISABLE and no campaign budget. */
final class TikTokAdsProvider extends HttpAdProvider {
    private final AdProperties.TikTok config;

    TikTokAdsProvider(AdProperties.TikTok config) {
        super("tiktok_ads", "TikTok Ads", "tiktok_ads");
        this.config = config;
    }

    @Override
    public String createPaused(AdDraft draft) throws AdCallFailed {
        String body = json(Map.of("advertiser_id", config.advertiserId(), "campaign_name", draft.source().name(),
                "objective_type", "TRAFFIC", "budget_mode", "BUDGET_MODE_INFINITE", "operation_status", "DISABLE"));
        return required(ok(call(config.baseUrl() + "/campaign/create/", headers(), body, true)).path("data").path("campaign_id"), true);
    }

    @Override
    public CostReport costReport(LocalDate from, LocalDate to) throws AdCallFailed {
        String url = config.baseUrl() + "/report/integrated/get/?advertiser_id=" + encode(config.advertiserId())
                + "&report_type=BASIC&data_level=AUCTION_ADVERTISER&dimensions=" + encode("[\"advertiser_id\"]")
                + "&metrics=" + encode("[\"spend\",\"impressions\",\"clicks\"]") + "&start_date=" + from + "&end_date=" + to;
        JsonNode metrics = ok(call(url, headers(), null, false)).path("data").path("list").path(0).path("metrics");
        return new CostReport(metrics.path("spend").asString("0"), metrics.path("impressions").asLong(0),
                metrics.path("clicks").asLong(0));
    }

    /** TikTok reports failures as HTTP 200 with a non-zero code. */
    private static JsonNode ok(JsonNode answer) throws AdCallFailed {
        if (answer.path("code").asInt(-1) != 0) throw new AdCallFailed("provider_rejected", false);
        return answer;
    }

    private Map<String, String> headers() {
        return Map.of("Access-Token", config.accessToken(), "Content-Type", "application/json");
    }
}
