package com.zangar.homeservices.restrictions.application;

/** What can be restricted, and the only operations the server refuses for it. */
public enum SubjectType {
    /** Refused: creating a booking request (ADR-017). Everything else keeps working. */
    CLIENT("new_orders"),
    /** Refused: the specialist workspace endpoints; support requests stay open (ADR-011). */
    SPECIALIST("pro_workspace");

    private final String refuses;

    SubjectType(String refuses) { this.refuses = refuses; }

    public String code() { return name().toLowerCase(java.util.Locale.ROOT); }

    public String refuses() { return refuses; }

    public static SubjectType of(String code) { return valueOf(code.toUpperCase(java.util.Locale.ROOT)); }
}
