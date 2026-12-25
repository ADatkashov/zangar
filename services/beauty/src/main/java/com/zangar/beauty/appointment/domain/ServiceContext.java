package com.zangar.beauty.appointment.domain;

import java.time.ZoneId;
import java.util.UUID;

/** Bookable service snapshot used to offer and validate slots. */
public record ServiceContext(
        UUID id,
        UUID partnerId,
        String partnerName,
        String city,
        String timezone,
        String titleRu,
        String titleKk,
        String titleEn,
        String priceType,
        int priceFromTenge,
        String currency,
        int durationMinutes,
        int bufferMinutes) {
    public int occupiedMinutes() { return durationMinutes + bufferMinutes; }
    public ZoneId zone() { return ZoneId.of(timezone); }
}
