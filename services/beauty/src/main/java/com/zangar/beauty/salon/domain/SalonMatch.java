package com.zangar.beauty.salon.domain;

import com.zangar.beauty.appointment.domain.SalonDay;

/** A salon found by a search, in result order, with what the availability filter needs. */
public record SalonMatch(SalonDay day, Integer distanceMeters) {}
