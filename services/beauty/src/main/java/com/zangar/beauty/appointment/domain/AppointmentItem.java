package com.zangar.beauty.appointment.domain;

import java.util.UUID;

/** One service of a visit as it was priced when booked. */
public record AppointmentItem(
        UUID serviceId, String title, String priceType, int priceFromTenge, int durationMinutes, int bufferMinutes) {}
