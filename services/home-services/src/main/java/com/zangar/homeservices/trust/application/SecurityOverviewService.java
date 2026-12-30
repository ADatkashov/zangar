package com.zangar.homeservices.trust.application;

import com.zangar.homeservices.shared.WireTime;
import com.zangar.homeservices.trust.application.TrustDtos.EventView;
import com.zangar.homeservices.trust.application.TrustDtos.Summary;
import com.zangar.homeservices.trust.infrastructure.FraudRepository;
import com.zangar.homeservices.trust.infrastructure.IncidentRepository;
import com.zangar.homeservices.trust.infrastructure.SecurityEventRepository;
import com.zangar.homeservices.web.ControlPage;
import com.zangar.homeservices.web.ControlQuery;
import java.time.Clock;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.time.format.DateTimeParseException;
import java.util.Set;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Read side of the security dashboard: real counts only. */
@Service
public class SecurityOverviewService {
    /** Raw query parameters of the event list. */
    public record EventQuery(String type, String severity, String result, String actor, String resourceType, String resourceId,
                             UUID cityId, String from, String to, String sort, String order) {}

    private final SecurityEventRepository events;
    private final IncidentRepository incidents;
    private final FraudRepository fraud;
    private final Clock clock;

    SecurityOverviewService(SecurityEventRepository events, IncidentRepository incidents, FraudRepository fraud, Clock clock) {
        this.events = events;
        this.incidents = incidents;
        this.fraud = fraud;
        this.clock = clock;
    }

    @Transactional(readOnly = true)
    public Summary summary(int days) {
        if (days < 1 || days > 90) throw ControlQuery.invalid("days must be 1-90");
        LocalDate last = LocalDate.ofInstant(clock.instant(), WireTime.ZONE);
        LocalDate first = last.minusDays(days - 1L);
        OffsetDateTime from = first.atStartOfDay(WireTime.ZONE).toOffsetDateTime();
        var byType = events.countBy("type", from);
        return new Summary(first.toString(), last.toString(), byType.stream().mapToLong(c -> c.count()).sum(), byType,
                events.countBy("severity", from), events.countByCity(from), events.series(first, last),
                incidents.openBySeverity(), fraud.openCases());
    }

    public ControlPage<EventView> events(EventQuery q, int limit, int offset) {
        ControlQuery.page(limit, offset, 100);
        if ((long) offset + limit > events.deepestRow()) {
            throw ControlQuery.invalid("narrow the filters: only the first " + events.deepestRow() + " events can be paged");
        }
        String sort = q.sort() == null ? "occurredAt" : q.sort();
        String order = q.order() == null ? "desc" : q.order();
        if (!Set.of("occurredAt", "severity").contains(sort) || !Set.of("asc", "desc").contains(order)) {
            throw ControlQuery.invalid("sort is occurredAt or severity, order is asc or desc");
        }
        var filter = new SecurityEventRepository.Filter(value(q.type()), value(q.severity()), value(q.result()), value(q.actor()),
                value(q.resourceType()), value(q.resourceId()), q.cityId(), instant(q.from()), instant(q.to()));
        return new ControlPage<>(events.count(filter), events.page(filter, "severity".equals(sort), "asc".equals(order), limit, offset));
    }

    private static String value(String v) {
        String t = ControlQuery.text(v);
        return t.isEmpty() ? null : t;
    }

    private static OffsetDateTime instant(String v) {
        if (v == null || v.isBlank()) return null;
        try {
            return java.time.Instant.parse(v).atOffset(ZoneOffset.UTC);
        } catch (DateTimeParseException e) {
            throw ControlQuery.invalid("from and to are ISO-8601 instants");
        }
    }
}
