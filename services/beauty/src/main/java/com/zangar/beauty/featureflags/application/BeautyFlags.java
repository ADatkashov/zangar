package com.zangar.beauty.featureflags.application;

/** Platform flag keys consumed by Beauty (seeded by services/feature-flags V1). */
public final class BeautyFlags {
    private BeautyFlags() {}

    /** Gates the whole partner cabinet API (/api/v1/partner/**). */
    public static final String PARTNER_CABINET = "beauty.partner_cabinet";

    /**
     * Switches the whole Beauty direction: public discovery, new bookings and time moves, the specialist and
     * salon changes. Existing bookings stay readable, cancellable and can be finished; Control is never gated.
     * The platform service must be seeded with this key: an unknown key is off.
     */
    public static final String DIRECTION = "beauty.enabled";
}
