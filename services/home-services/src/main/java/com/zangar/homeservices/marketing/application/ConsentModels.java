package com.zangar.homeservices.marketing.application;

/** Inputs and results of the consent use cases. */
public final class ConsentModels {
    private ConsentModels() {}

    public record Consent(boolean push, boolean sms, boolean email, int quietStartMinute, int quietEndMinute, int maxPerWeek) {}

    /** Null fields are left unchanged. */
    public record Update(Boolean push, Boolean sms, Boolean email, Integer quietStartMinute, Integer quietEndMinute, Integer maxPerWeek) {}

    public record ChannelStats(String channel, long granted, long withdrawn) {}

    public record DeliveryPref(int quietStartMinute, int quietEndMinute, int maxPerWeek) {
        /** Applies until the customer chooses otherwise: quiet from 21:00 to 09:00, three messages a week. */
        public static final DeliveryPref DEFAULT = new DeliveryPref(1260, 540, 3);
    }
}
