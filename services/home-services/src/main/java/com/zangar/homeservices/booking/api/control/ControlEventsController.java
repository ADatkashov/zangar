package com.zangar.homeservices.booking.api.control;

import com.zangar.homeservices.booking.application.EventsDtos.EventPage;
import com.zangar.homeservices.booking.application.control.ControlEventsService;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/** Control events feed (any active operator). */
@RestController
@RequestMapping("/api/v1")
class ControlEventsController {
    private static final String ORDERS_READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'ORDERS_READ')";

    private final ControlEventsService events;

    ControlEventsController(ControlEventsService events) {
        this.events = events;
    }

    @GetMapping("/control/events")
    @PreAuthorize(ORDERS_READ)
    EventPage list(@RequestParam(defaultValue = "7") int days, @RequestParam(defaultValue = "") String severity,
                   @RequestParam(defaultValue = "50") int limit, @RequestParam(defaultValue = "0") int offset) {
        return events.page(days, severity, limit, offset);
    }
}
