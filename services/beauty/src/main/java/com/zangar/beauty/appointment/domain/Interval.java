package com.zangar.beauty.appointment.domain;

import java.time.Instant;

/** Half-open occupied time, including the post-service buffer. */
public record Interval(Instant start, Instant end) {
    public boolean overlaps(Interval other) {
        return start.isBefore(other.end) && other.start.isBefore(end);
    }
}
