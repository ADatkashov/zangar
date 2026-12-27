package com.zangar.homeservices.shared;

import java.time.Instant;
import java.time.OffsetDateTime;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.time.format.DateTimeFormatter;

/** The business time zone and the wire format of timestamps, shared by every module. */
public final class WireTime {
    public static final ZoneId ZONE = ZoneId.of("Asia/Almaty");

    private WireTime() {}

    /** Booking and event timestamps use the same local offset on the wire. */
    public static String iso(OffsetDateTime t) {
        return t.atZoneSameInstant(ZONE).toOffsetDateTime().format(DateTimeFormatter.ISO_OFFSET_DATE_TIME);
    }

    public static String iso(Instant t) {
        return iso(t.atOffset(ZoneOffset.UTC));
    }

    public static String isoOrNull(OffsetDateTime t) {
        return t == null ? null : iso(t);
    }
}
