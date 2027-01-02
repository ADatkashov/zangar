package com.zangar.beauty.appointment.domain;

import java.time.LocalTime;

/** Proposed weekly hours of one ISO weekday, as checked against upcoming bookings. */
public record WorkingDay(int weekday, LocalTime startTime, LocalTime endTime) {}
