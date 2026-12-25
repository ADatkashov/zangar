package com.zangar.homeservices.catalog.domain;

import com.zangar.homeservices.web.ApiException;
import java.time.Duration;
import java.time.LocalTime;
import org.springframework.http.HttpStatus;

public record OfferHours(LocalTime start, LocalTime end, int minutes) {
    public static OfferHours checked(LocalTime start, LocalTime end, Integer minutes) {
        LocalTime ws = start == null ? LocalTime.of(9, 0) : start;
        LocalTime we = end == null ? LocalTime.of(20, 0) : end;
        int slot = minutes == null ? 60 : minutes;
        if (!we.isAfter(ws) || Duration.between(ws, we).toMinutes() < slot) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_hours", "Working hours must fit at least one slot");
        }
        return new OfferHours(ws, we, slot);
    }
}
