package com.zangar.beauty.featureflags.application;

/** Platform flag keys consumed by Beauty (seeded by services/feature-flags V1). */
public final class BeautyFlags {
    private BeautyFlags() {}

    /** Gates the whole partner cabinet API (/api/v1/partner/**). */
    public static final String PARTNER_CABINET = "beauty.partner_cabinet";
}
