package com.zangar.homeservices.settings.application;

import java.util.List;
import java.util.Map;

/** Integration status for Control. */
public final class IntegrationModels {
    private IntegrationModels() {}

    public record Integration(String key, String status, String provider, Long todayCount, String lastActivityAt, String note) {}

    public record Integrations(List<Integration> items, Map<String, Long> counts) {}
}
