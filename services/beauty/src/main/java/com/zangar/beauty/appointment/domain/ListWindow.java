package com.zangar.beauty.appointment.domain;

import com.zangar.beauty.web.ApiException;
import java.time.LocalDate;
import org.springframework.http.HttpStatus;

/**
 * One page of an appointment list. {@code from}/{@code to} are salon-local visit dates, both inclusive. With
 * {@code from} pages run forward from it; without it page 0 holds the newest visits and later pages older ones.
 */
public record ListWindow(LocalDate from, LocalDate to, int page, int size) {
    public static final int MAX_SIZE = 200;

    public ListWindow {
        if (page < 0 || size < 1 || size > MAX_SIZE || (from != null && to != null && from.isAfter(to))) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Invalid date range or page");
        }
    }

    public long offset() { return (long) page * size; }

    public boolean forward() { return from != null; }
}
