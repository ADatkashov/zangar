package com.zangar.beauty.appointment.domain;

import com.zangar.beauty.web.ApiException;
import java.time.Duration;
import java.time.Instant;
import org.springframework.http.HttpStatus;

/** Rules that compare a visit's start with the current time. */
public final class VisitTiming {
    private VisitTiming() {}

    /** A visit cannot be started or completed long before its booked time. */
    public static void requireDue(Instant slotStart, Instant now, Duration early) {
        if (now.isBefore(slotStart.minus(early))) {
            throw new ApiException(HttpStatus.CONFLICT, "too_early", "The visit has not started yet");
        }
    }

    /** An unanswered request can always be withdrawn; a confirmed visit only before the window closes. */
    public static boolean consumerMayChange(String status, Instant slotStart, Instant now, Duration window) {
        return "pending".equals(status) || now.isBefore(slotStart.minus(window));
    }

    public static void requireConsumerMayChange(String status, Instant slotStart, Instant now, Duration window) {
        if (!consumerMayChange(status, slotStart, now, window)) {
            throw new ApiException(HttpStatus.CONFLICT, "cancel_window_closed",
                    "It is too late to change this booking; contact the salon");
        }
    }
}
