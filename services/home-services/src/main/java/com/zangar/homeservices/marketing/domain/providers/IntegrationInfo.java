package com.zangar.homeservices.marketing.domain.providers;

import java.util.List;

/** What an external integration needs from configuration. Holds setting names only, never a value. */
public record IntegrationInfo(String key, String kind, boolean enabled, List<String> missingSettings) {
    /** Switched on with everything it needs: the real adapter answers. */
    public boolean live() {
        return enabled && missingSettings.isEmpty();
    }

    /** {@code not_configured}, {@code disabled} or {@code configured}. */
    public String configuration() {
        if (!missingSettings.isEmpty()) return "not_configured";
        return enabled ? "configured" : "disabled";
    }
}
