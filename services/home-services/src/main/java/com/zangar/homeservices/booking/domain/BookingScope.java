package com.zangar.homeservices.booking.domain;

import java.util.UUID;

/** Who may touch a booking: every non-null field narrows the WHERE clause, so a scope can never be skipped by omission. */
public record BookingScope(UUID partnerId, String consumer, UUID specialistId) {
    public static BookingScope ofPartner(UUID p) { return new BookingScope(p, null, null); }
    public static BookingScope ofConsumer(String c) { return new BookingScope(null, c, null); }
    public static BookingScope ofSpecialist(UUID s) { return new BookingScope(null, null, s); }
}
