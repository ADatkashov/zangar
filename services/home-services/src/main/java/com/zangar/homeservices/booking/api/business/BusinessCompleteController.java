package com.zangar.homeservices.booking.api.business;

import com.zangar.homeservices.booking.application.business.BusinessCompleteService;
import com.zangar.homeservices.booking.application.Dtos.PartnerBookingView;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** D6 / ref 28: completion of an order by the company. Authorization of the member role is decided in the service (BOOKINGS_COMPLETE). */
@RestController
@RequestMapping("/api/v1")
class BusinessCompleteController {
    private final BusinessCompleteService service;

    /** Business completion of an order (D6, ref 28): the reason is mandatory and rides on the audit event detail. */
    public record BusinessComplete(@NotBlank @Size(max = 240) String reason) {}

    BusinessCompleteController(BusinessCompleteService service) { this.service = service; }

    @PostMapping("/partner/booking-requests/{id}/complete")
    @PreAuthorize("hasAuthority('ROLE_business')")
    PartnerBookingView complete(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody BusinessComplete body) {
        return service.complete(jwt.getSubject(), id, body.reason());
    }
}
