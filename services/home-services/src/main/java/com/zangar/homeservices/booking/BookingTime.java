package com.zangar.homeservices.booking;

import java.time.OffsetDateTime;
import java.time.ZoneId;
import java.time.format.DateTimeFormatter;

/** Booking and event timestamps use the same local offset on the wire. */
final class BookingTime {
    static final ZoneId ZONE = ZoneId.of("Asia/Almaty");

    private BookingTime() {}

    static String iso(OffsetDateTime t) {
        return t.atZoneSameInstant(ZONE).toOffsetDateTime().format(DateTimeFormatter.ISO_OFFSET_DATE_TIME);
    }
}
