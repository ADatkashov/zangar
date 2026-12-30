package com.zangar.homeservices.marketing.api.control;

import java.time.OffsetDateTime;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import com.zangar.homeservices.marketing.application.AttributionModels.Summary;
import com.zangar.homeservices.marketing.application.AttributionService;

/** First/last-touch aggregates for Control. */
@RestController
class AttributionControlController {
    private static final String MARKETING_READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'MARKETING_READ')";

    private final AttributionService attribution;

    AttributionControlController(AttributionService attribution) {
        this.attribution = attribution;
    }

    @GetMapping("/api/v1/control/marketing/attribution/summary")
    @PreAuthorize(MARKETING_READ)
    Summary summary(@RequestParam(defaultValue = "last_touch") String model,
                    @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE_TIME) OffsetDateTime from,
                    @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE_TIME) OffsetDateTime to) {
        return attribution.summary(model, from, to);
    }
}
