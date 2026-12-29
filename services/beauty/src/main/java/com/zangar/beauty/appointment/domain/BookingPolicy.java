package com.zangar.beauty.appointment.domain;

import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.List;

/** Booking window and slot grid rules. */
public final class BookingPolicy {
    private static final int HORIZON_DAYS = 60;
    private static final int GRID_MINUTES = 15;
    private static final int MINUTES_PER_DAY = 1440;

    private BookingPolicy() {}

    public static boolean withinBookingWindow(LocalDate day, LocalDate today) {
        return !day.isBefore(today) && !day.isAfter(lastBookableDay(today));
    }

    public static LocalDate lastBookableDay(LocalDate today) {
        return today.plusDays(HORIZON_DAYS);
    }

    /** Slot starts on the grid whose occupied time (duration and buffer) fits the working window. */
    public static List<Instant> grid(int occupiedMinutes, ZoneId zone, LocalDate date, WorkingWindow window) {
        List<Instant> starts = new ArrayList<>();
        LocalTime cursor = window.start();
        int last = window.end().toSecondOfDay() / 60 - occupiedMinutes;
        while (cursor.toSecondOfDay() / 60 <= last) {
            starts.add(date.atTime(cursor).atZone(zone).toInstant());
            if (cursor.toSecondOfDay() / 60 + GRID_MINUTES >= MINUTES_PER_DAY) break;
            cursor = cursor.plusMinutes(GRID_MINUTES);
        }
        return starts;
    }
}
