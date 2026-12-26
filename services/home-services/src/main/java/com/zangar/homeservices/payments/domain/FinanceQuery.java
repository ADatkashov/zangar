package com.zangar.homeservices.payments.domain;

import com.zangar.homeservices.shared.WireTime;
import com.zangar.homeservices.web.ApiException;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.time.ZoneId;
import java.util.Set;
import org.springframework.http.HttpStatus;

/** Input limits of the finance list screens: page window, search text and calendar period. */
public final class FinanceQuery {
    private FinanceQuery() {}

    public static final ZoneId ZONE = WireTime.ZONE;
    public static final Set<String> STATUSES = Set.of("created", "processing", "succeeded", "failed", "cancelled", "refunded", "partially_refunded");

    /** Local calendar day range [from, to] in the business time zone, as half-open timestamps. */
    public record Range(OffsetDateTime from, OffsetDateTime to) {
        public static Range of(LocalDate from, LocalDate to) {
            if (from != null && to != null && to.isBefore(from)) throw bad("to must not be before from");
            if (from != null && to != null && from.plusDays(366).isBefore(to)) throw bad("The period is limited to 366 days");
            return new Range(from == null ? null : from.atStartOfDay(ZONE).toOffsetDateTime(),
                    to == null ? null : to.plusDays(1).atStartOfDay(ZONE).toOffsetDateTime());
        }
    }

    public static ApiException bad(String message) {
        return new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", message);
    }

    public static void page(int limit, int offset, int max) {
        if (limit < 1 || limit > max || offset < 0 || offset > 100_000) throw bad("Invalid page parameters");
    }

    public static String text(String q) {
        String t = q == null ? "" : q.strip();
        if (t.length() > 120) throw bad("Search text is too long");
        return t;
    }
}
