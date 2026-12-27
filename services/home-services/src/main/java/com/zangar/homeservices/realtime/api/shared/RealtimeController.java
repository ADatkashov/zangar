package com.zangar.homeservices.realtime.api.shared;

import com.zangar.homeservices.realtime.application.RealtimeReplay;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/** Missed signals for the Client, Business and Pro apps after a reconnect. */
@RestController
class RealtimeController {
    private final RealtimeReplay replay;

    RealtimeController(RealtimeReplay replay) { this.replay = replay; }

    @GetMapping("/api/v1/realtime/events")
    @PreAuthorize("hasAnyAuthority('ROLE_consumer', 'ROLE_business', 'ROLE_pro')")
    RealtimeReplay.Page events(Authentication authentication, @RequestParam(required = false) String cursor) {
        return replay.since(authentication, cursor);
    }
}
