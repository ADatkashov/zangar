package com.zangar.homeservices.booking;

import com.zangar.homeservices.booking.Dtos.*;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1")
class EstimateController {
    private final EstimateService service;

    EstimateController(EstimateService service) {
        this.service = service;
    }

    @GetMapping("/control/booking-requests/{id}/estimates")
    @PreAuthorize("hasAuthority('ROLE_control')")
    List<EstimateView> controlEstimates(@PathVariable UUID id) { return service.controlEstimates(id); }

    // ---- estimates and extra work ---------------------------------------------------------------------------------

    @GetMapping("/pro/jobs/{id}/estimates")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    List<EstimateView> proEstimates(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.proEstimates(jwt.getSubject(), id); }

    @PostMapping("/pro/jobs/{id}/estimates")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    ResponseEntity<EstimateView> propose(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody ProposeEstimate body) {
        return ResponseEntity.status(HttpStatus.CREATED).body(service.propose(jwt.getSubject(), id, body));
    }

    @PostMapping("/pro/jobs/{id}/estimates/{estimateId}/withdraw")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    EstimateView withdraw(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID estimateId) {
        return service.withdraw(jwt.getSubject(), id, estimateId);
    }

    @GetMapping("/booking-requests/{id}/estimates")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    List<EstimateView> consumerEstimates(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.consumerEstimates(jwt.getSubject(), id); }

    @PostMapping("/booking-requests/{id}/estimates/{estimateId}/approve")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    EstimateView approve(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID estimateId) {
        return service.decideEstimate(jwt.getSubject(), id, estimateId, true);
    }

    @PostMapping("/booking-requests/{id}/estimates/{estimateId}/reject")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    EstimateView reject(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID estimateId) {
        return service.decideEstimate(jwt.getSubject(), id, estimateId, false);
    }

    @GetMapping("/partner/booking-requests/{id}/estimates")
    @PreAuthorize("hasAuthority('ROLE_business')")
    List<EstimateView> partnerEstimates(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.partnerEstimates(jwt.getSubject(), id); }
}
