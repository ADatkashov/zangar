package com.zangar.homeservices.jobs.api.business;

import com.zangar.homeservices.jobs.application.EstimateService;
import com.zangar.homeservices.jobs.application.JobDtos.*;
import com.zangar.homeservices.jobs.application.WorkReportDtos;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** Estimates and extra work: business endpoints. */
@RestController
@RequestMapping("/api/v1")
class BusinessEstimateController {
    private final EstimateService service;

    BusinessEstimateController(EstimateService service) {
        this.service = service;
    }

    @PostMapping("/partner/booking-requests/{id}/estimates")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @ResponseStatus(HttpStatus.CREATED)
    EstimateView partnerPropose(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody ProposeEstimate body) {
        return service.partnerPropose(jwt.getSubject(), id, body);
    }

    @PutMapping("/partner/booking-requests/{id}/estimates/{estimateId}")
    @PreAuthorize("hasAuthority('ROLE_business')")
    EstimateView partnerRevise(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID estimateId,
                               @Valid @RequestBody WorkReportDtos.ReviseEstimate body) {
        return service.partnerRevise(jwt.getSubject(), id, estimateId, body);
    }

    @GetMapping("/partner/booking-requests/{id}/estimates")
    @PreAuthorize("hasAuthority('ROLE_business')")
    List<EstimateView> partnerEstimates(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.partnerEstimates(jwt.getSubject(), id); }
}
