package com.zangar.homeservices.realtime.api.control;

import com.zangar.homeservices.realtime.application.RealtimeReplay;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/** Missed signals for Control; under /control so the control audience is required and the web BFF forwards it. */
@RestController
class ControlRealtimeController {
    private static final String ORDERS_READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'ORDERS_READ')";

    private final RealtimeReplay replay;

    ControlRealtimeController(RealtimeReplay replay) { this.replay = replay; }

    @GetMapping("/api/v1/control/realtime/events")
    @PreAuthorize(ORDERS_READ)
    RealtimeReplay.Page events(Authentication authentication, @RequestParam(required = false) String cursor) {
        return replay.since(authentication, cursor);
    }
}
