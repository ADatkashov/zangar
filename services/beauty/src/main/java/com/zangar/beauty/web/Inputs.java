package com.zangar.beauty.web;

/** Normalisation of free-text request values. */
public final class Inputs {
    private Inputs() {}

    public static String blankToNull(String value) {
        return value == null || value.isBlank() ? null : value.strip();
    }
}
