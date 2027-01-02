package com.zangar.homeservices.trust.domain;

/**
 * The rule engine observes and asks a human. ENFORCE additionally refuses one specific action, only for a rule whose
 * refusal the server implements ({@link #ENFORCEABLE}); no mode blocks or restricts an account.
 */
public enum RuleMode {
    DISABLED, MONITOR_ONLY, MANUAL_REVIEW, ENFORCE;

    /** Rules that may be set to ENFORCE; the database holds the same list (V124). */
    public static final java.util.Set<String> ENFORCEABLE = java.util.Set.of("client_booking_burst");
}
