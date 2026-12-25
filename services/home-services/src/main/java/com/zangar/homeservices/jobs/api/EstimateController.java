package com.zangar.homeservices.jobs.api;

import com.zangar.homeservices.booking.application.Dtos.*;
import com.zangar.homeservices.jobs.application.EstimateService;
import com.zangar.homeservices.jobs.application.WorkReportDtos;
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

    @PutMapping("/pro/jobs/{id}/estimates/{estimateId}")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    EstimateView proRevise(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID estimateId,
                           @Valid @RequestBody WorkReportDtos.ReviseEstimate body) {
        return service.proRevise(jwt.getSubject(), id, estimateId, body);
    }

    @PutMapping("/partner/booking-requests/{id}/estimates/{estimateId}")
    @PreAuthorize("hasAuthority('ROLE_business')")
    EstimateView partnerRevise(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID estimateId,
                               @Valid @RequestBody WorkReportDtos.ReviseEstimate body) {
        return service.partnerRevise(jwt.getSubject(), id, estimateId, body);
    }

    @GetMapping("/booking-requests/{id}/estimates")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    List<EstimateView> consumerEstimates(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.consumerEstimates(jwt.getSubject(), id); }

    @PostMapping("/booking-requests/{id}/estimates/{estimateId}/approve")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    EstimateView approve(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID estimateId,
                         @RequestParam(required = false) Integer revision) {
        return service.decideEstimate(jwt.getSubject(), id, estimateId, true, revision);
    }

    @PostMapping("/booking-requests/{id}/estimates/{estimateId}/reject")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    EstimateView reject(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID estimateId,
                        @RequestParam(required = false) Integer revision) {
        return service.decideEstimate(jwt.getSubject(), id, estimateId, false, revision);
    }

    @GetMapping("/partner/booking-requests/{id}/estimates")
    @PreAuthorize("hasAuthority('ROLE_business')")
    List<EstimateView> partnerEstimates(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.partnerEstimates(jwt.getSubject(), id); }
}
