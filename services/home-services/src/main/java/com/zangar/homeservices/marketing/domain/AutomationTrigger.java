package com.zangar.homeservices.marketing.domain;

import java.util.Arrays;
import java.util.Optional;

/**
 * What can start a scenario. Only triggers this service has real data for are available; the rest are listed with the reason,
 * so nobody builds a scenario on data that does not exist.
 */
public enum AutomationTrigger {
    CONSENTED_NO_ORDER(SubjectType.CONSUMER, "Gave push consent and has never placed an order", null),
    CHECKOUT_NOT_COMPLETED(SubjectType.CONSUMER, "Saved checkout draft that did not become an order (drafts are kept 30 days)", null),
    INACTIVE_CUSTOMER(SubjectType.CONSUMER, "No completed order for inactiveDays and no order in progress", null),
    ORDER_WITHOUT_REVIEW(SubjectType.CONSUMER, "Completed order without a review", null),
    BUSINESS_WITHOUT_SERVICES(SubjectType.PARTNER, "Business without an active service", null),
    BUSINESS_WITHOUT_SPECIALISTS(SubjectType.PARTNER, "Business without an active specialist", null),
    SPECIALIST_NOT_ACTIVATED(SubjectType.SPECIALIST, "Active specialist without a linked Pro account", null),
    SPECIALIST_CONSENTED_NO_JOBS(SubjectType.PRO_USER, "Specialist gave Pro push consent and has no completed job", null),
    BUSINESS_USER_WITHOUT_SERVICES(SubjectType.BUSINESS_USER,
            "Business user gave Business push consent and the company has no active service", null),
    REGISTERED_NO_ORDER(SubjectType.CONSUMER, "Registered and has not ordered",
            "Registration is owned by Identity; this service records no registration date (use consented_no_order)"),
    BEAUTY_BOOKING_NOT_COMPLETED(SubjectType.CONSUMER, "Beauty booking not completed",
            "Beauty is a separate service with its own database; no event or contract brings this data here");

    public enum SubjectType {
        CONSUMER(Audience.CLIENT), PARTNER(null), SPECIALIST(null), PRO_USER(Audience.PRO), BUSINESS_USER(Audience.BUSINESS);

        private final Audience audience;

        SubjectType(Audience audience) {
            this.audience = audience;
        }

        /** The marketing audience whose accounts the subjects are; empty for companies and specialist records. */
        public Optional<Audience> audience() {
            return Optional.ofNullable(audience);
        }
    }

    private final SubjectType subject;
    private final String description;
    private final String unavailableReason;

    AutomationTrigger(SubjectType subject, String description, String unavailableReason) {
        this.subject = subject;
        this.description = description;
        this.unavailableReason = unavailableReason;
    }

    public String code() {
        return name().toLowerCase(java.util.Locale.ROOT);
    }

    public SubjectType subject() {
        return subject;
    }

    public String description() {
        return description;
    }

    public String unavailableReason() {
        return unavailableReason;
    }

    public boolean available() {
        return unavailableReason == null;
    }

    public static Optional<AutomationTrigger> of(String code) {
        return Arrays.stream(values()).filter(t -> t.code().equals(code)).findFirst();
    }
}
