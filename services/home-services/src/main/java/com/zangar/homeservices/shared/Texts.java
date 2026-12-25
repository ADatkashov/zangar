package com.zangar.homeservices.shared;

/** Text normalisation shared by every module. */
public final class Texts {
    private Texts() {}

    public static String blankToNull(String value) {
        return value == null || value.isBlank() ? null : value.strip();
    }
}
