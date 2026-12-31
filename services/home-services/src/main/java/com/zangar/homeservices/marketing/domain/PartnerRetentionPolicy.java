package com.zangar.homeservices.marketing.domain;

import java.util.Locale;

/**
 * What happens to a partner lead nobody has processed. PRELIMINARY: 90 days was set by the owner pending legal review
 * (docs/marketing/PARTNER_ACQUISITION.md). "Unprocessed" means still NEW_LEAD with no contact logged, no other stage in
 * its history and no linked application or partner; the age counts from the day the lead was entered.
 */
public record PartnerRetentionPolicy(boolean enabled, int days, Action action) {
    public static final int DEFAULT_DAYS = 90;
    public static final int MAX_DAYS = 1095;

    public enum Action { ANONYMISE, DELETE }

    public PartnerRetentionPolicy {
        if (days < 1 || days > MAX_DAYS) {
            throw new IllegalArgumentException("Partner lead retention must be 1.." + MAX_DAYS + " days");
        }
    }

    public static PartnerRetentionPolicy of(boolean enabled, int days, String action) {
        return new PartnerRetentionPolicy(enabled, days, Action.valueOf(action.strip().toUpperCase(Locale.ROOT)));
    }
}
