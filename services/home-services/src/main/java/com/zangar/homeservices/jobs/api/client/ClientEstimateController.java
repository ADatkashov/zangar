package com.zangar.homeservices.jobs.api.client;

import com.zangar.homeservices.jobs.application.EstimateService;
import com.zangar.homeservices.jobs.application.JobDtos.*;
import java.util.List;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** Estimates and extra work: client endpoints. */
@RestController
@RequestMapping("/api/v1")
class ClientEstimateController {
    private final EstimateService service;

    ClientEstimateController(EstimateService service) {
        this.service = service;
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
}
