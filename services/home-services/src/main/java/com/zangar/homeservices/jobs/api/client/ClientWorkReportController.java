package com.zangar.homeservices.jobs.api.client;

import com.zangar.homeservices.jobs.application.WorkReportDtos.*;
import com.zangar.homeservices.jobs.application.WorkReportService;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** Work stages and master comment (ref 24): client endpoints. */
@RestController
@RequestMapping("/api/v1")
class ClientWorkReportController {
    private final WorkReportService service;

    ClientWorkReportController(WorkReportService service) {
        this.service = service;
    }

    @GetMapping("/booking-requests/{id}/work-report")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    WorkReport consumerReport(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.consumerReport(jwt.getSubject(), id); }
}
