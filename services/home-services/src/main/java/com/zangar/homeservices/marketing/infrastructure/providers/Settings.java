package com.zangar.homeservices.marketing.infrastructure.providers;

import com.zangar.homeservices.marketing.domain.providers.IntegrationInfo;
import java.util.ArrayList;
import java.util.List;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

/** Collects the names of the settings an integration still lacks. */
final class Settings {
    private static final Logger LOG = LoggerFactory.getLogger(Settings.class);

    private final List<String> missing = new ArrayList<>();

    Settings need(String variable, String value) {
        if (value == null || value.isBlank()) missing.add(variable);
        return this;
    }

    Settings need(String variable, long value) {
        if (value <= 0) missing.add(variable);
        return this;
    }

    IntegrationInfo info(String key, String kind, boolean enabled) {
        if (enabled && !missing.isEmpty()) LOG.warn("integration {} is enabled but not configured; missing {}", key, missing);
        return new IntegrationInfo(key, kind, enabled, List.copyOf(missing));
    }
}
