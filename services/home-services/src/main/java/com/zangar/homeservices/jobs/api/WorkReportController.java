package com.zangar.homeservices.jobs.api;

import com.zangar.homeservices.jobs.application.WorkReportDtos.*;
import com.zangar.homeservices.jobs.application.WorkReportService;
import jakarta.validation.Valid;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** Work stages and master comment (ref 24). Photos of the report stay on the photo endpoints. */
@RestController
@RequestMapping("/api/v1")
class WorkReportController {
    private final WorkReportService service;

    WorkReportController(WorkReportService service) {
        this.service = service;
    }

    @GetMapping("/pro/jobs/{id}/work-report")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    WorkReport proReport(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.proReport(jwt.getSubject(), id); }

    @PostMapping("/pro/jobs/{id}/stages")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    ResponseEntity<StageView> proAddStage(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody AddStage body,
                                          @RequestHeader(value = "Idempotency-Key", required = false) String key) {
        return ResponseEntity.status(HttpStatus.CREATED).body(service.addStage(jwt.getSubject(), true, id, body, key));
    }

    @PatchMapping("/pro/jobs/{id}/stages/{stageId}")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    StageView proUpdateStage(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID stageId, @Valid @RequestBody UpdateStage body) {
        return service.updateStage(jwt.getSubject(), true, id, stageId, body);
    }

    @PutMapping("/pro/jobs/{id}/master-comment")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    MasterComment proComment(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody SetMasterComment body) {
        return service.setMasterComment(jwt.getSubject(), true, id, body);
    }

    @GetMapping("/booking-requests/{id}/work-report")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    WorkReport consumerReport(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.consumerReport(jwt.getSubject(), id); }

    @GetMapping("/partner/booking-requests/{id}/work-report")
    @PreAuthorize("hasAuthority('ROLE_business')")
    WorkReport partnerReport(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.partnerReport(jwt.getSubject(), id); }

    @PostMapping("/partner/booking-requests/{id}/stages")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ResponseEntity<StageView> partnerAddStage(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody AddStage body,
                                              @RequestHeader(value = "Idempotency-Key", required = false) String key) {
        return ResponseEntity.status(HttpStatus.CREATED).body(service.addStage(jwt.getSubject(), false, id, body, key));
    }

    @PatchMapping("/partner/booking-requests/{id}/stages/{stageId}")
    @PreAuthorize("hasAuthority('ROLE_business')")
    StageView partnerUpdateStage(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID stageId, @Valid @RequestBody UpdateStage body) {
        return service.updateStage(jwt.getSubject(), false, id, stageId, body);
    }

    @PutMapping("/partner/booking-requests/{id}/master-comment")
    @PreAuthorize("hasAuthority('ROLE_business')")
    MasterComment partnerComment(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody SetMasterComment body) {
        return service.setMasterComment(jwt.getSubject(), false, id, body);
    }
}
