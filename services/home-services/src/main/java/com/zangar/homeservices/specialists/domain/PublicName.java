package com.zangar.homeservices.specialists.domain;

/** How a specialist is named to customers: the surname never leaves the server in full. */
public final class PublicName {
    private PublicName() {}

    /** "Ерлан Сериков" -> "Ерлан С.". */
    public static String of(String full) {
        String[] parts = full.strip().split("\\s+");
        if (parts.length < 2) return parts[0];
        String last = parts[parts.length - 1];
        return parts[0] + " " + last.substring(0, last.offsetByCodePoints(0, 1)).toUpperCase() + ".";
    }
}
