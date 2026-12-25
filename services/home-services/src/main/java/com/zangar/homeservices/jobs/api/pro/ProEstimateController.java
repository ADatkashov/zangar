package com.zangar.homeservices.jobs.api.pro;

import com.zangar.homeservices.jobs.application.EstimateService;
import com.zangar.homeservices.jobs.application.JobDtos.*;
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

/** Estimates and extra work: pro endpoints. */
@RestController
@RequestMapping("/api/v1")
class ProEstimateController {
    private final EstimateService service;

    ProEstimateController(EstimateService service) {
        this.service = service;
    }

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
}
