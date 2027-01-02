package com.zangar.homeservices.marketing.application;

import com.zangar.homeservices.web.ApiException;
import java.time.Duration;
import java.time.OffsetDateTime;
import org.springframework.http.HttpStatus;

/** A reporting period: both bounds optional, the default is the last 30 days up to now, at most 366 days. */
public record ReportingWindow(OffsetDateTime from, OffsetDateTime to) {
    public static ReportingWindow of(OffsetDateTime requestedFrom, OffsetDateTime requestedTo) {
        OffsetDateTime to = requestedTo == null ? OffsetDateTime.now() : requestedTo;
        OffsetDateTime from = requestedFrom == null ? to.minusDays(30) : requestedFrom;
        if (!to.isAfter(from) || Duration.between(from, to).toDays() > 366) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_period", "The reporting period is invalid");
        }
        return new ReportingWindow(from, to);
    }
}
