package com.zangar.homeservices.booking.api;

import com.zangar.homeservices.booking.application.BookingCallService;
import com.zangar.homeservices.booking.application.Dtos.CallSessionView;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1")
class BookingCallController {
    private final BookingCallService service;

    BookingCallController(BookingCallService service) {
        this.service = service;
    }

    @PostMapping("/partner/booking-requests/{id}/call")
    @PreAuthorize("hasAuthority('ROLE_business')")
    CallSessionView requestCall(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return service.requestCall(jwt.getSubject(), id);
    }

    /** B2: platform-mediated call to the booking's customer (masked name only, no phone numbers). */
    @PostMapping("/pro/jobs/{id}/call")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    CallSessionView proRequestCall(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.requestProCall(jwt.getSubject(), id); }
}
