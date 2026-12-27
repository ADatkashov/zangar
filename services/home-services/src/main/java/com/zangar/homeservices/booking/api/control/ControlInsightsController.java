package com.zangar.homeservices.booking.api.control;

import com.zangar.homeservices.booking.application.control.ControlBookingService;
import com.zangar.homeservices.booking.application.InsightsDtos.DashboardInsights;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/** Control dashboard insights (control role only; aggregates, no personal data). */
@RestController
@RequestMapping("/api/v1")
class ControlInsightsController {
    private final ControlBookingService control;

    ControlInsightsController(ControlBookingService control) { this.control = control; }

    @GetMapping("/control/dashboard/insights")
    @PreAuthorize("hasAuthority('ROLE_control')")
    DashboardInsights dashboardInsights(@RequestParam(defaultValue = "1") int days, @RequestParam(defaultValue = "0") int ago) {
        return control.insights(days, ago);
    }
}
