package com.zangar.platformcore.identity.domain;

/** The state-carrying records a domain reports. The wire type is {@code identity.<code>.state}. */
public enum RecordKind {
    PROFILE, ADDRESS, OPERATOR, DEVICE, DELIVERY_PREF;

    public String code() {
        return name().toLowerCase(java.util.Locale.ROOT);
    }

    public String eventType() {
        return "identity." + code() + ".state";
    }
}
