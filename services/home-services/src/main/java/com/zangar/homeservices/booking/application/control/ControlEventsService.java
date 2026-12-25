package com.zangar.homeservices.booking.application.control;

import com.zangar.homeservices.booking.application.EventsDtos.EventPage;
import com.zangar.homeservices.booking.infrastructure.ControlEventsRepository;
import com.zangar.homeservices.web.ApiException;
import java.time.Clock;
import java.time.Duration;
import java.util.Set;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

/** The platform events feed, derived from existing records. */
@Service
public class ControlEventsService {
    private static final Set<String> SEVERITIES = Set.of("", "critical", "warning", "confirmation", "info");

    private final ControlEventsRepository events;
    private final Clock clock;

    ControlEventsService(ControlEventsRepository events, Clock clock) {
        this.events = events;
        this.clock = clock;
    }

    public EventPage page(int days, String severity, int limit, int offset) {
        if (days < 1 || days > 90 || limit < 1 || limit > 100 || offset < 0 || !SEVERITIES.contains(severity)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_events_query",
                    "days 1-90, limit 1-100, offset >= 0 and a known severity are required");
        }
        var now = clock.instant();
        return events.page(now.minus(Duration.ofDays(days)), now.plusSeconds(1), severity, limit, offset);
    }
}
