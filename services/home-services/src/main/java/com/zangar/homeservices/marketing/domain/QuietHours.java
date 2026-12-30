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

    /** Minutes from {@code minuteOfDay} until the window ends; 0 outside quiet hours. */
    public static int minutesUntilEnd(int startMinute, int endMinute, int minuteOfDay) {
        return isQuiet(startMinute, endMinute, minuteOfDay) ? Math.floorMod(endMinute - minuteOfDay, 1440) : 0;
    }
}
