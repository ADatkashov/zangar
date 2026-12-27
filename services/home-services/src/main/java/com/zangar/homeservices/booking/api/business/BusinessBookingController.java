package com.zangar.homeservices.booking.api.business;

import com.zangar.homeservices.booking.application.Dtos.CancelOrder;
import com.zangar.homeservices.booking.application.Dtos.*;
import com.zangar.homeservices.booking.application.business.PartnerBookingService;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** The company's order book; the tenant is resolved server-side from membership. */
@RestController
@RequestMapping("/api/v1")
class BusinessBookingController {
    private final PartnerBookingService service;

    BusinessBookingController(PartnerBookingService service) {
        this.service = service;
    }

    @GetMapping("/partner/booking-requests")
    @PreAuthorize("hasAuthority('ROLE_business')")
    List<PartnerBookingView> partnerRequests(@AuthenticationPrincipal Jwt jwt, @RequestParam(required = false) String status) {
        return service.partnerBookings(jwt.getSubject(), status);
    }

    @GetMapping("/partner/booking-requests/{id}/events")
    @PreAuthorize("hasAuthority('ROLE_business')")
    List<PartnerEventView> partnerEvents(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return service.partnerTimeline(jwt.getSubject(), id);
    }

    @PostMapping("/partner/booking-requests/{id}/confirm")
    @PreAuthorize("hasAuthority('ROLE_business')")
    PartnerBookingView confirm(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.decide(jwt.getSubject(), id, true, null); }

    @PostMapping("/partner/booking-requests/{id}/decline")
    @PreAuthorize("hasAuthority('ROLE_business')")
    PartnerBookingView decline(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id,
                               @RequestBody(required = false) @Valid DeclineRequest body) {
        return service.decide(jwt.getSubject(), id, false, body);
    }

    @PostMapping("/partner/booking-requests/{id}/assign")
    @PreAuthorize("hasAuthority('ROLE_business')")
    PartnerBookingView assign(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody Assign body) {
        return service.assign(jwt.getSubject(), id, body.specialistId());
    }

    @PostMapping("/partner/booking-requests/{id}/cancel")
    @PreAuthorize("hasAuthority('ROLE_business')")
    PartnerBookingView partnerCancel(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id,
                                     @RequestBody(required = false) @Valid CancelOrder body) {
        return service.partnerCancel(jwt.getSubject(), id, body == null ? null : body.category());
    }
}
