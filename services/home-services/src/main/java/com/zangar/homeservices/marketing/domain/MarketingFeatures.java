package com.zangar.homeservices.marketing.domain;

import java.util.Set;

/** Feature flags of the marketing domain. A missing or false row means OFF (fail closed). */
public final class MarketingFeatures {
    private MarketingFeatures() {}

    /** Discounts paid (wholly or partly) with ZANGAR money: funding ZANGAR (stored 'platform') and SHARED. Off. */
    public static final String PLATFORM_FUNDING = "marketing.platform_funding";

    public static final Set<String> KNOWN = Set.of(PLATFORM_FUNDING, "marketing.campaigns", "marketing.promo_codes", "marketing.referrals",
            "marketing.push", "marketing.ads_paid", "marketing.external_providers", "marketing.ai",
            "marketing.automation", "marketing.deep_links");

    public record Flag(String key, boolean enabled, String updatedAt) {}
}
