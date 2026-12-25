package com.zangar.beauty.appointment.domain;

import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.util.ArrayList;
import java.util.List;

/** Booking window and slot grid rules. */
public final class BookingPolicy {
    private static final int HORIZON_DAYS = 60;
    private static final int GRID_MINUTES = 15;

    private BookingPolicy() {}

    public static boolean withinBookingWindow(LocalDate day, LocalDate today) {
        return !day.isBefore(today) && !day.isAfter(today.plusDays(HORIZON_DAYS));
    }

    /** Slot starts on the grid whose occupied time (duration and buffer) fits the working window. */
    public static List<Instant> grid(ServiceContext service, LocalDate date, WorkingWindow window) {
        List<Instant> starts = new ArrayList<>();
        LocalTime cursor = window.start();
        while (!cursor.plusMinutes(service.occupiedMinutes()).isAfter(window.end())) {
            starts.add(date.atTime(cursor).atZone(service.zone()).toInstant());
            cursor = cursor.plusMinutes(GRID_MINUTES);
        }
        return starts;
    }
}
