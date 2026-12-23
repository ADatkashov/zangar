package com.zangar.homeservices.booking;

import com.zangar.homeservices.booking.Dtos.PartnerBookingView;
import com.zangar.homeservices.booking.Dtos.PartnerReschedule;
import jakarta.validation.Valid;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/** Ref 26: a company moves an order to a new slot and records why. */
@RestController
@RequestMapping("/api/v1")
class PartnerRescheduleController {
    private final PartnerRescheduleService service;

    PartnerRescheduleController(PartnerRescheduleService service) { this.service = service; }

    @PostMapping("/partner/booking-requests/{id}/reschedule")
    @PreAuthorize("hasAuthority('ROLE_business')")
    PartnerBookingView partnerReschedule(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody PartnerReschedule body) {
        return service.reschedule(jwt.getSubject(), id, body.slot(), body.reason());
    }
}
