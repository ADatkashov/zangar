package com.zangar.homeservices.marketing.domain;

/** Quiet-hours window in minutes after local midnight; it may wrap midnight. Equal start and end means no quiet hours. */
public final class QuietHours {
    private QuietHours() {}

    public static boolean isQuiet(int startMinute, int endMinute, int minuteOfDay) {
        if (startMinute == endMinute) return false;
        return startMinute < endMinute
                ? minuteOfDay >= startMinute && minuteOfDay < endMinute
                : minuteOfDay >= startMinute || minuteOfDay < endMinute;
    }
}
