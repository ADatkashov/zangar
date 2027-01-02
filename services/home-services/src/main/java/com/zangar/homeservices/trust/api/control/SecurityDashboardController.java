package com.zangar.homeservices.trust.api.control;

import com.zangar.homeservices.trust.application.SecurityOverviewService;
import com.zangar.homeservices.trust.application.SecurityOverviewService.EventQuery;
import com.zangar.homeservices.trust.application.TrustDtos.EventView;
import com.zangar.homeservices.trust.application.TrustDtos.Summary;
import com.zangar.homeservices.web.ControlPage;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.ModelAttribute;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/** Security summary and event log. */
@RestController
@RequestMapping("/api/v1/control/security")
class SecurityDashboardController {
    private static final String READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'SECURITY_READ')";

    private final SecurityOverviewService overview;

    SecurityDashboardController(SecurityOverviewService overview) {
        this.overview = overview;
    }

    @GetMapping("/summary")
    @PreAuthorize(READ)
    Summary summary(@RequestParam(defaultValue = "30") int days) {
        return overview.summary(days);
    }

    @GetMapping("/events")
    @PreAuthorize(READ)
    ControlPage<EventView> events(@ModelAttribute EventQuery query, @RequestParam(defaultValue = "50") int limit,
                                  @RequestParam(defaultValue = "0") int offset) {
        return overview.events(query, limit, offset);
    }
}
