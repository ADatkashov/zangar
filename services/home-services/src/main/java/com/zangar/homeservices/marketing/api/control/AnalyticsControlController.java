package com.zangar.homeservices.marketing.api.control;

import com.zangar.homeservices.marketing.application.control.AnalyticsModels.Funnels;
import com.zangar.homeservices.marketing.application.control.AnalyticsModels.Retention;
import com.zangar.homeservices.marketing.application.control.AnalyticsModels.Revenue;
import com.zangar.homeservices.marketing.application.control.AnalyticsModels.Summary;
import com.zangar.homeservices.marketing.application.control.AnalyticsModels.SupplyDemand;
import com.zangar.homeservices.marketing.application.control.GrowthAnalyticsService;
import java.time.OffsetDateTime;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/** Growth analytics for Control: aggregates only. */
@RestController
@RequestMapping("/api/v1/control/marketing/analytics")
class AnalyticsControlController {
    private static final String MARKETING_READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'MARKETING_READ')";

    private final GrowthAnalyticsService analytics;

    AnalyticsControlController(GrowthAnalyticsService analytics) {
        this.analytics = analytics;
    }

    @GetMapping("/funnels")
    @PreAuthorize(MARKETING_READ)
    Funnels funnels(@RequestParam(required = false) OffsetDateTime from, @RequestParam(required = false) OffsetDateTime to,
                    @RequestParam(required = false) String city) {
        return analytics.funnels(from, to, city);
    }

    @GetMapping("/retention")
    @PreAuthorize(MARKETING_READ)
    Retention retention(@RequestParam(required = false) String city, @RequestParam(defaultValue = "6") int months) {
        return analytics.retention(city, months);
    }

    @GetMapping("/summary")
    @PreAuthorize(MARKETING_READ)
    Summary summary(@RequestParam(required = false) OffsetDateTime from, @RequestParam(required = false) OffsetDateTime to,
                    @RequestParam(required = false) String city) {
        return analytics.summary(from, to, city);
    }

    @GetMapping("/revenue")
    @PreAuthorize(MARKETING_READ)
    Revenue revenue(@RequestParam(required = false) OffsetDateTime from, @RequestParam(required = false) OffsetDateTime to,
                    @RequestParam(required = false) String city) {
        return analytics.revenue(from, to, city);
    }

    @GetMapping("/supply-demand")
    @PreAuthorize(MARKETING_READ)
    SupplyDemand supplyDemand(@RequestParam(required = false) OffsetDateTime from, @RequestParam(required = false) OffsetDateTime to,
                              @RequestParam(required = false) String city) {
        return analytics.supplyDemand(from, to, city);
    }
}
