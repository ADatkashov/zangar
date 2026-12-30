package com.zangar.homeservices.marketing.domain;

import java.util.Set;

/** Channels whose campaigns spend external money. */
public final class PaidChannels {
    private PaidChannels() {}

    private static final Set<String> CHANNELS = Set.of("google_ads", "meta_ads", "tiktok_ads", "influencer");

    public static Set<String> all() {
        return CHANNELS;
    }

    public static boolean isPaid(String channel) {
        return CHANNELS.contains(channel);
    }
}
