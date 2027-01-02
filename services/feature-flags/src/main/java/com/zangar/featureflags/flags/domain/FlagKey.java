package com.zangar.featureflags.flags.domain;

import java.util.regex.Pattern;

/** Flag key shape, mirrored by the database CHECK constraint in V1__feature_flags.sql. */
public final class FlagKey {
    private static final Pattern VALID = Pattern.compile("^[a-z][a-z0-9_.]{1,59}$");

    private FlagKey() {}

    public static boolean isValid(String key) {
        return key != null && VALID.matcher(key).matches();
    }
}
