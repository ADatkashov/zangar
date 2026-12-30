package com.zangar.homeservices.marketing.infrastructure.providers;

import com.zangar.homeservices.shared.OutboundHttp;
import java.net.URI;
import java.time.Duration;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;

/**
 * Yandex Direct, cost report only: campaigns have no yandex_ads channel yet, so nothing is created there. The report service
 * answers TSV without headers; 201 and 202 mean the report is not ready yet.
 */
final class YandexAdsProvider extends HttpAdProvider {
    private final AdProperties.Yandex config;
    private final OutboundHttp http = new OutboundHttp();

    YandexAdsProvider(AdProperties.Yandex config) {
        super("yandex_ads", "Yandex Direct", null);
        this.config = config;
    }

    @Override
    public CostReport costReport(LocalDate from, LocalDate to) throws AdCallFailed {
        String body = json(Map.of("params", Map.of(
                "SelectionCriteria", Map.of("DateFrom", from.toString(), "DateTo", to.toString()),
                "FieldNames", List.of("Cost", "Impressions", "Clicks"), "ReportName", "zangar " + from + " " + to,
                "ReportType", "ACCOUNT_PERFORMANCE_REPORT", "DateRangeType", "CUSTOM_DATE", "Format", "TSV",
                "IncludeVAT", "YES")));
        Map<String, String> headers = new java.util.HashMap<>(Map.of("Authorization", "Bearer " + config.oauthToken(),
                "Content-Type", "application/json", "returnMoneyInMicros", "false", "skipReportHeader", "true",
                "skipColumnHeader", "true", "skipReportSummary", "true"));
        if (config.clientLogin() != null && !config.clientLogin().isBlank()) headers.put("Client-Login", config.clientLogin());
        OutboundHttp.Reply reply;
        try {
            reply = http.send(URI.create(config.baseUrl() + "/reports"), headers, body, Duration.ofSeconds(20));
        } catch (OutboundHttp.NoAnswer e) {
            throw new AdCallFailed("provider_unreachable", false);
        }
        if (reply.status() == 201 || reply.status() == 202) throw new AdCallFailed("report_not_ready", false);
        if (reply.status() != 200) throw new AdCallFailed("provider_rejected", false);
        String[] row = reply.body().strip().split("\t");
        if (reply.body().isBlank()) return new CostReport("0", 0, 0);
        if (row.length < 3) throw new AdCallFailed("provider_unreadable_answer", false);
        return new CostReport(row[0], number(row[1]), number(row[2]));
    }

    private static long number(String value) throws AdCallFailed {
        try {
            return "--".equals(value) ? 0 : Long.parseLong(value.strip());
        } catch (NumberFormatException e) {
            throw new AdCallFailed("provider_unreadable_answer", false);
        }
    }
}
