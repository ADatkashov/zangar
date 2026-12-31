package com.zangar.homeservices.marketing.domain;

import java.util.Arrays;
import java.util.Locale;
import java.util.Optional;

/**
 * Who a marketing message is for. One account may be in several audiences; consent, delivery preferences and the weekly cap
 * belong to the pair (account, audience), so opting in as a customer never opts anyone in as a specialist or a business user.
 */
public enum Audience {
    CLIENT, PRO, BUSINESS;

    /** The application whose devices receive this audience's messages. */
    public String app() {
        return name().toLowerCase(Locale.ROOT);
    }

    /** By exact name; empty for anything else. */
    public static Optional<Audience> of(String name) {
        return Arrays.stream(values()).filter(a -> a.name().equals(name)).findFirst();
    }
}
