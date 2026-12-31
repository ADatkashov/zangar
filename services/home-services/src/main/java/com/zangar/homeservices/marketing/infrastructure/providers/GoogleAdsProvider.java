package com.zangar.homeservices.marketing.infrastructure.providers;

import java.time.LocalDate;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import tools.jackson.databind.JsonNode;

/**
 * Google Ads REST API with an OAuth refresh token. A campaign needs a budget resource first; both are created, the campaign
 * PAUSED. The daily budget comes from configuration because the ad account's currency may not be tenge.
 */
final class GoogleAdsProvider extends HttpAdProvider {
    private final AdProperties.Google config;

    GoogleAdsProvider(AdProperties.Google config) {
        super("google_ads", "Google Ads", "google_ads");
        this.config = config;
    }

    @Override
    public String createPaused(AdDraft draft) throws AdCallFailed {
        Map<String, String> headers = headers();
        String name = draft.source().name() + " " + draft.source().campaignId();
        String budget = mutate("campaignBudgets", headers, Map.of("name", name,
                "amountMicros", String.valueOf(config.pausedDailyBudgetMicros()), "explicitlyShared", false));
        return mutate("campaigns", headers, Map.of("name", name, "status", "PAUSED", "advertisingChannelType", "SEARCH",
                "campaignBudget", budget, "manualCpc", Map.of(),
                "containsEuPoliticalAdvertising", "DOES_NOT_CONTAIN_EU_POLITICAL_ADVERTISING"));
    }

    @Override
    public CostReport costReport(LocalDate from, LocalDate to) throws AdCallFailed {
        String query = "SELECT metrics.cost_micros, metrics.impressions, metrics.clicks FROM customer "
                + "WHERE segments.date BETWEEN '" + from + "' AND '" + to + "'";
        JsonNode metrics = call(customer() + "/googleAds:search", headers(), json(Map.of("query", query)), false)
                .path("results").path(0).path("metrics");
        return new CostReport(java.math.BigDecimal.valueOf(metrics.path("costMicros").asLong(0), 6).toPlainString(),
                metrics.path("impressions").asLong(0), metrics.path("clicks").asLong(0));
    }

    private String mutate(String resource, Map<String, String> headers, Map<String, Object> create) throws AdCallFailed {
        String body = json(Map.of("operations", List.of(Map.of("create", create))));
        return required(call(customer() + "/" + resource + ":mutate", headers, body, true)
                .path("results").path(0).path("resourceName"), true);
    }

    private String customer() {
        return config.baseUrl() + "/customers/" + encode(config.customerId());
    }

    private Map<String, String> headers() throws AdCallFailed {
        String form = "grant_type=refresh_token&client_id=" + encode(config.clientId()) + "&client_secret="
                + encode(config.clientSecret()) + "&refresh_token=" + encode(config.refreshToken());
        String token = required(call(config.tokenUrl(), Map.of("Content-Type", "application/x-www-form-urlencoded"), form, false)
                .path("access_token"), false);
        Map<String, String> headers = new HashMap<>(Map.of("Authorization", "Bearer " + token,
                "developer-token", config.developerToken(), "Content-Type", "application/json"));
        if (config.loginCustomerId() != null && !config.loginCustomerId().isBlank()) {
            headers.put("login-customer-id", config.loginCustomerId());
        }
        return headers;
    }
}
