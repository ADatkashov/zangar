package com.zangar.beauty.reports.api.control;

import com.zangar.beauty.shared.Routed;
import com.zangar.beauty.reports.application.ShardedAnalytics;
import com.zangar.beauty.reports.domain.PlatformAnalytics;
import java.time.LocalDate;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@Routed(Routed.By.IN_HANDLER)
public class ControlAnalyticsController {
    private final ShardedAnalytics sharded;

    public ControlAnalyticsController(ShardedAnalytics sharded) {
        this.sharded = sharded;
    }

    @GetMapping("/api/v1/control/analytics")
    @PreAuthorize("hasAuthority('ROLE_control') and @operators.can(authentication, 'ANALYTICS_READ')")
    PlatformAnalytics analytics(
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate from,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate to,
            @RequestParam(required = false) String city) {
        return sharded.analytics(from, to, city);
    }
}
