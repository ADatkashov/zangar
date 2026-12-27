package com.zangar.homeservices.booking.domain;

/** B2: the only consumer identity partner and Pro views carry. */
public final class CustomerName {
    private CustomerName() {}

    /** First name + surname initial ("Айгерим Н."), never more. */
    public static String mask(String displayName, String surname) {
        if (displayName == null || displayName.isBlank()) return null;
        String first = displayName.strip().split("\\s+")[0];
        if (surname == null || surname.isBlank()) return first;
        String initial = surname.strip().substring(0, 1).toUpperCase(java.util.Locale.ROOT);
        return first + " " + initial + ".";
    }
}
