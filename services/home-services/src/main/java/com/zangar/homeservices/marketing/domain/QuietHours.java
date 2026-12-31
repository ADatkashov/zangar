package com.zangar.homeservices.marketing.domain;

import java.util.List;

/** Quiet-hours window in minutes after local midnight; it may wrap midnight. Equal start and end means no quiet hours. */
public final class QuietHours {
    private QuietHours() {}

    private static final int DAY = 1440;

    public record Window(int startMinute, int endMinute) {}

    /**
     * Minutes from {@code minuteOfDay} until none of the windows applies, so that windows that touch or overlap are
     * waited out together; 0 if none applies now, a day when together they cover all of it.
     */
    public static int minutesUntilAllEnd(List<Window> windows, int minuteOfDay) {
        int total = 0;
        int step;
        do {
            int at = Math.floorMod(minuteOfDay + total, DAY);
            step = windows.stream().mapToInt(w -> minutesUntilEnd(w.startMinute(), w.endMinute(), at)).max().orElse(0);
            total += step;
        } while (step > 0 && total < DAY);
        return Math.min(total, DAY);
    }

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
