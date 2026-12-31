package com.zangar.homeservices.shared;

import java.util.UUID;

/**
 * Where modules report security-relevant facts. Implemented by the trust module; recording never fails the caller and
 * joins the caller's transaction, so an event exists only when the action it describes was committed. Pass ids and
 * codes only: never personal data, tokens or free text.
 */
public interface SecurityEvents {

    void record(Event event);

    /**
     * The account of {@code subject} is being erased, in the caller's transaction, on the shard it is bound to. A
     * failure stops the erasure: it is retried.
     */
    default void subjectErased(String subject) { }

    /** What happened. {@code bounded} events can be repeated at will by a caller and are kept once per actor and minute. */
    enum Type {
        ACCESS_DENIED("MEDIUM", true), WRITE_RATE_LIMITED("LOW", true),
        SESSION_REVOKED("INFO", false), DATA_EXPORTED("LOW", false),
        ACCOUNT_DELETION_REQUESTED("LOW", false, true),
        OPERATOR_INVITED("HIGH", false), OPERATOR_ROLE_CHANGED("HIGH", false),
        OPERATOR_DEACTIVATED("MEDIUM", false), OPERATOR_ACTIVATED("HIGH", false),
        SPECIALIST_VERIFIED("INFO", false), SPECIALIST_UNVERIFIED("LOW", false),
        SPECIALIST_RESTRICTED("MEDIUM", false), SPECIALIST_UNRESTRICTED("LOW", false),
        COMPANY_MEMBER_REMOVED("MEDIUM", false),
        CLIENT_BLOCKED("MEDIUM", false), CLIENT_UNBLOCKED("LOW", false),
        APPEAL_FILED("INFO", false), APPEAL_DECIDED("LOW", false),
        INCIDENT_CREATED("MEDIUM", false), INCIDENT_CHANGED("INFO", false),
        FRAUD_CASE_OPENED("MEDIUM", false), FRAUD_CASE_DECIDED("INFO", false),
        RISK_RULE_CHANGED("MEDIUM", false), SECURITY_POLICY_CHANGED("MEDIUM", false), BOOKING_REFUSED_BY_RULE("LOW", true),
        VERIFICATION_APPROVED("INFO", false), VERIFICATION_REJECTED("LOW", false),
        VERIFICATION_REVOKED("MEDIUM", false), VERIFICATION_EXPIRED("INFO", false);

        private final String severity;
        private final boolean denied;
        private final boolean bounded;

        Type(String severity, boolean denied) {
            this(severity, denied, denied);
        }

        Type(String severity, boolean denied, boolean bounded) {
            this.severity = severity;
            this.denied = denied;
            this.bounded = bounded;
        }

        public String severity() { return severity; }

        public boolean denied() { return denied; }

        /** True when a caller can repeat it at will: then at most one row is kept per actor and minute. */
        public boolean bounded() { return bounded; }
    }

    /**
     * {@code actor} null means the authenticated caller of the current request (nothing is recorded without one).
     * {@code cityRef} is the id of a city, partner or specialist whose city the event belongs to.
     */
    record Event(Type type, String actor, String action, String resourceType, String resourceId, String reasonCode,
                 UUID cityRef) {

        public static Event of(Type type, String action, String resourceType, Object resourceId) {
            return new Event(type, null, action, resourceType, resourceId == null ? null : resourceId.toString(), null, null);
        }

        public Event inCityOf(UUID ref) {
            return new Event(type, actor, action, resourceType, resourceId, reasonCode, ref);
        }
    }
}
