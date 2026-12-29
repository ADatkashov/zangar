package com.zangar.beauty.reports.domain;

import com.zangar.beauty.web.ApiException;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import org.springframework.http.HttpStatus;

/** 1..366 salon-local dates, both inclusive; by default the last 30 days. */
public record ReportPeriod(LocalDate from, LocalDate to) {
    private static final int DEFAULT_DAYS = 30;
    private static final int MAX_DAYS = 366;

    public static ReportPeriod of(LocalDate from, LocalDate to, LocalDate today) {
        LocalDate end = to != null ? to : today;
        LocalDate start = from != null ? from : end.minusDays(DEFAULT_DAYS - 1L);
        if (start.isAfter(end) || ChronoUnit.DAYS.between(start, end) >= MAX_DAYS) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "The period must be 1..366 days");
        }
        return new ReportPeriod(start, end);
    }
}
