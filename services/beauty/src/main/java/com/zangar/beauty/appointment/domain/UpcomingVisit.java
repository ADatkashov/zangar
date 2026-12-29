package com.zangar.beauty.appointment.domain;

import java.util.UUID;

/** A live future booking; {@code specialistId} is null while any master may take it. */
public record UpcomingVisit(String number, UUID specialistId, Interval time) {}
