package com.zangar.homeservices.analytics.application;

import com.zangar.homeservices.web.ApiException;
import java.time.Duration;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.springframework.http.HttpStatus;

/** Validated report parameters (slot 096). Everything that reaches SQL is either a bound parameter or a value picked from a fixed set. */
public record ReportFilter(String type, OffsetDateTime from, OffsetDateTime to, String group, String city, UUID categoryId, UUID partnerId,
                           List<String> statuses, boolean paidOnly) {
    static final Set<String> TYPES = Set.of("orders", "finance", "business");
    static final Set<String> GROUPS = Set.of("day", "week", "month");
    static final Set<String> STATUSES = Set.of("pending", "confirmed", "declined", "cancelled", "assigned", "accepted", "en_route", "arrived", "in_progress", "completed");
    static final int MAX_DAYS = 366;

    public static ReportFilter of(String type, OffsetDateTime from, OffsetDateTime to, String group, String city, UUID categoryId, UUID partnerId,
                                  List<String> statuses, boolean paidOnly) {
        if (type == null || !TYPES.contains(type)) throw invalid("invalid_type", "Unknown report type");
        String g = group == null || group.isBlank() ? "day" : group;
        if (!GROUPS.contains(g)) throw invalid("invalid_group", "Unknown grouping");
        if (from == null || to == null || !to.isAfter(from) || Duration.between(from, to).toDays() > MAX_DAYS) {
            throw invalid("invalid_period", "The reporting period is invalid");
        }
        String c = city == null || city.isBlank() ? null : city.strip();
        if (c != null && !c.matches("^[A-Za-z0-9_-]{1,40}$")) throw invalid("invalid_city", "Unknown city");
        List<String> st = statuses == null ? List.of() : statuses.stream().filter(s -> s != null && !s.isBlank()).map(String::strip).distinct().toList();
        if (st.size() > 10 || !STATUSES.containsAll(st)) throw invalid("invalid_status", "Unknown order status");
        return new ReportFilter(type, from, to, g, c, categoryId, partnerId, st, paidOnly);
    }

    public ReportFilter previous() {
        Duration len = Duration.between(from, to);
        return new ReportFilter(type, from.minus(len), from, group, city, categoryId, partnerId, statuses, paidOnly);
    }

    private static ApiException invalid(String code, String message) {
        return new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, code, message);
    }
}
