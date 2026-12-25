package com.zangar.homeservices.booking.api.control;

import com.zangar.homeservices.booking.application.EventsDtos.EventPage;
import com.zangar.homeservices.booking.infrastructure.ControlEventsRepository;
import com.zangar.homeservices.web.ApiException;
import java.time.Clock;
import java.time.Duration;
import java.util.Set;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/** Control events feed (control role only). */
@RestController
@RequestMapping("/api/v1")
class ControlEventsController {
    private static final Set<String> SEVERITIES = Set.of("", "critical", "warning", "confirmation", "info");

    private final ControlEventsRepository events;
    private final Clock clock;

    ControlEventsController(ControlEventsRepository events, Clock clock) {
        this.events = events;
        this.clock = clock;
    }

    @GetMapping("/control/events")
    @PreAuthorize("hasAuthority('ROLE_control')")
    EventPage list(@RequestParam(defaultValue = "7") int days, @RequestParam(defaultValue = "") String severity,
                   @RequestParam(defaultValue = "50") int limit, @RequestParam(defaultValue = "0") int offset) {
        if (days < 1 || days > 90 || limit < 1 || limit > 100 || offset < 0 || !SEVERITIES.contains(severity)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_events_query",
                    "days 1-90, limit 1-100, offset >= 0 and a known severity are required");
        }
        var now = clock.instant();
        return events.page(now.minus(Duration.ofDays(days)), now.plusSeconds(1), severity, limit, offset);
    }
}
