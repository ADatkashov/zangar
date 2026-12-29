package com.zangar.featureflags.flags.domain;

import java.util.List;

/**
 * The only keys a caller without a token may evaluate: the direction switches, because guests browse the public
 * catalogs. Adding a key here publishes its state to the internet.
 */
public final class PublicFlags {
    private PublicFlags() {}

    public static final List<String> KEYS = List.of("beauty.enabled", "home_services.enabled");

    public static boolean contains(String key) {
        return KEYS.contains(key);
    }
}
