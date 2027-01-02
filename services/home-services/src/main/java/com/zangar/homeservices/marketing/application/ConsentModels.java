package com.zangar.homeservices.marketing.application;

import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;

/** Inputs and results of the consent use cases. */
public final class ConsentModels {
    private ConsentModels() {}

    public record Consent(boolean push, boolean sms, boolean email, int quietStartMinute, int quietEndMinute, int maxPerWeek) {}

    /** Null fields are left unchanged. */
    public record Update(Boolean push, Boolean sms, Boolean email, Integer quietStartMinute, Integer quietEndMinute, Integer maxPerWeek) {}

    /**
     * Work in a direction another service owns, as that service told the person's own app. This service cannot check it,
     * so it is only ever used to choose offers for the same person, and only while their push consent is on.
     */
    public record Membership(@NotNull @Pattern(regexp = "beauty") String direction,
                             @Pattern(regexp = "[a-z][a-z0-9-]{1,40}") String city) {}

    public record ChannelStats(String channel, long granted, long withdrawn) {}

    public record DeliveryPref(int quietStartMinute, int quietEndMinute, int maxPerWeek) {
        /** Applies until the customer chooses otherwise: quiet from 21:00 to 09:00, three messages a week. */
        public static final DeliveryPref DEFAULT = new DeliveryPref(1260, 540, 3);
    }
}
