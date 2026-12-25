package com.zangar.homeservices.booking.api.business;

import com.zangar.homeservices.booking.application.Dtos.PartnerBookingView;
import com.zangar.homeservices.booking.application.PartnerRescheduleService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import java.time.OffsetDateTime;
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
    /** The reason is one of the fixed choices the screen offers. */
    record PartnerReschedule(@NotNull OffsetDateTime slot,
                             @NotNull @Pattern(regexp = "client_request|master_busy|materials_needed|other") String reason) {}

    private final PartnerRescheduleService service;

    PartnerRescheduleController(PartnerRescheduleService service) { this.service = service; }

    @PostMapping("/partner/booking-requests/{id}/reschedule")
    @PreAuthorize("hasAuthority('ROLE_business')")
    PartnerBookingView partnerReschedule(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody PartnerReschedule body) {
        return service.reschedule(jwt.getSubject(), id, body.slot(), body.reason());
    }
}
