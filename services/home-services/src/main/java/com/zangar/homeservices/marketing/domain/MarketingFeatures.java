package com.zangar.homeservices.marketing.domain;

import java.util.Set;

/** Feature flags of the marketing domain. A missing or false row means OFF (fail closed). */
public final class MarketingFeatures {
    private MarketingFeatures() {}

    public static final Set<String> KNOWN = Set.of("marketing.campaigns", "marketing.promo_codes", "marketing.referrals",
            "marketing.push", "marketing.ads_paid", "marketing.external_providers", "marketing.ai",
            "marketing.automation", "marketing.deep_links");

    public record Flag(String key, boolean enabled, String updatedAt) {}
}
