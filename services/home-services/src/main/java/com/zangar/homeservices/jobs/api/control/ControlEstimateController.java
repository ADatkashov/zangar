package com.zangar.homeservices.jobs.api.control;

import com.zangar.homeservices.jobs.application.EstimateService;
import com.zangar.homeservices.jobs.application.JobDtos.*;
import java.util.List;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.*;

/** Estimates and extra work: control endpoints. */
@RestController
@RequestMapping("/api/v1")
class ControlEstimateController {
    private final EstimateService service;

    ControlEstimateController(EstimateService service) {
        this.service = service;
    }

    @GetMapping("/control/booking-requests/{id}/estimates")
    @PreAuthorize("hasAuthority('ROLE_control')")
    List<EstimateView> controlEstimates(@PathVariable UUID id) { return service.controlEstimates(id); }
}
