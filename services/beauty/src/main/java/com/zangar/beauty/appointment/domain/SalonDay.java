package com.zangar.beauty.appointment.domain;

import java.time.ZoneId;
import java.util.UUID;

/** A salon and the shortest visit that would count as free time today. */
public record SalonDay(UUID partnerId, ZoneId zone, int shortestMinutes) {}
