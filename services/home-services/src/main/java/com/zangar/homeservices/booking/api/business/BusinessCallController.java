package com.zangar.homeservices.booking.api.business;

import com.zangar.homeservices.booking.application.BookingCallService;
import com.zangar.homeservices.booking.application.Dtos.CallSessionView;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** Mediated calls from the company to the booking's customer. */
@RestController
@RequestMapping("/api/v1")
class BusinessCallController {
    private final BookingCallService service;

    BusinessCallController(BookingCallService service) {
        this.service = service;
    }

    @PostMapping("/partner/booking-requests/{id}/call")
    @PreAuthorize("hasAuthority('ROLE_business')")
    CallSessionView requestCall(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return service.requestCall(jwt.getSubject(), id);
    }
}
