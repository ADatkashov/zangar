package com.zangar.homeservices.marketing.domain;

import java.time.LocalDate;

/**
 * Retention of partner business contacts. The periods are a working default, not legal advice: see the legal review points
 * in docs/marketing/PARTNER_ACQUISITION.md.
 */
public final class PartnerLeadRules {
    private PartnerLeadRules() {}

    public static final int DEFAULT_RETENTION_MONTHS = 12;
    public static final int MAX_RETENTION_MONTHS = 36;

    /** A missing date gets the default; a date in the past or beyond the maximum is refused (null). */
    public static LocalDate retention(LocalDate requested, LocalDate today) {
        if (requested == null) return today.plusMonths(DEFAULT_RETENTION_MONTHS);
        return requested.isAfter(today) && !requested.isAfter(today.plusMonths(MAX_RETENTION_MONTHS)) ? requested : null;
    }
}
