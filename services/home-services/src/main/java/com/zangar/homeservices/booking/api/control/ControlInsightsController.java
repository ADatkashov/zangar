package com.zangar.homeservices.booking.api.control;

import com.zangar.homeservices.booking.application.control.ControlBookingService;
import com.zangar.homeservices.booking.application.InsightsDtos.DashboardInsights;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/** Control dashboard insights (money figures: FINANCE_READ or ANALYTICS_READ; no personal data). */
@RestController
@RequestMapping("/api/v1")
class ControlInsightsController {
    private static final String INSIGHTS = "hasAuthority('ROLE_control') and (@operators.can(authentication, 'FINANCE_READ') or @operators.can(authentication, 'ANALYTICS_READ'))";

    private final ControlBookingService control;

    ControlInsightsController(ControlBookingService control) { this.control = control; }

    @GetMapping("/control/dashboard/insights")
    @PreAuthorize(INSIGHTS)
    DashboardInsights dashboardInsights(@RequestParam(defaultValue = "1") int days, @RequestParam(defaultValue = "0") int ago) {
        return control.insights(days, ago);
    }
}
