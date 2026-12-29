package com.zangar.beauty.featureflags.application;

/** Platform flag keys consumed by Beauty (seeded by services/feature-flags V1 and V2). */
public final class BeautyFlags {
    private BeautyFlags() {}

    /** Gates the whole partner cabinet API (/api/v1/partner/**). */
    public static final String PARTNER_CABINET = "beauty.partner_cabinet";

    /**
     * Switches the whole Beauty direction: public discovery, new bookings and time moves, the specialist and
     * salon changes. Existing bookings stay readable, cancellable and can be finished; Control is never gated.
     * Seeded on by the platform service (an unknown key is off), which also evaluates it for guests without a token.
     */
    public static final String DIRECTION = "beauty.enabled";
}
