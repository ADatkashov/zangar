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
    private static final String ORDERS_READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'ORDERS_READ')";

    private final EstimateService service;

    ControlEstimateController(EstimateService service) {
        this.service = service;
    }

    @GetMapping("/control/booking-requests/{id}/estimates")
    @PreAuthorize(ORDERS_READ)
    List<EstimateView> controlEstimates(@PathVariable UUID id) { return service.controlEstimates(id); }
}
