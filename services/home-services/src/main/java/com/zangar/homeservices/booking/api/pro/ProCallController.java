package com.zangar.homeservices.booking.api.pro;

import com.zangar.homeservices.booking.application.BookingCallService;
import com.zangar.homeservices.booking.application.Dtos.CallSessionView;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** Mediated calls from the specialist to the customer of their own job. */
@RestController
@RequestMapping("/api/v1")
class ProCallController {
    private final BookingCallService service;

    ProCallController(BookingCallService service) {
        this.service = service;
    }

    /** B2: platform-mediated call to the booking's customer (masked name only, no phone numbers). */
    @PostMapping("/pro/jobs/{id}/call")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    CallSessionView proRequestCall(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.requestProCall(jwt.getSubject(), id); }
}
