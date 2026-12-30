package com.zangar.homeservices.marketing.api.control;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotNull;
import java.time.OffsetDateTime;
import java.util.List;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import com.zangar.homeservices.marketing.application.MarketingFlags;
import com.zangar.homeservices.marketing.application.control.MarketingFlagAdminService;
import com.zangar.homeservices.marketing.application.control.MarketingOverviewService;
import com.zangar.homeservices.marketing.application.control.OverviewModels.Overview;
import com.zangar.homeservices.marketing.domain.MarketingEvents;
import com.zangar.homeservices.marketing.domain.MarketingFeatures.Flag;

/** Marketing overview, feature flags and the event catalog for ZANGAR Control. */
@RestController
@RequestMapping("/api/v1/control/marketing")
class MarketingConfigControlController {
    private static final String ADMINS_MANAGE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'ADMINS_MANAGE')";
    private static final String MARKETING_READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'MARKETING_READ')";

    record FlagBody(@NotNull Boolean enabled) {}

    record EventDefinitionView(String name, int version, String source, List<String> properties) {}

    private final MarketingFlags flags;
    private final MarketingFlagAdminService admin;
    private final MarketingOverviewService overview;

    MarketingConfigControlController(MarketingFlags flags, MarketingFlagAdminService admin, MarketingOverviewService overview) {
        this.flags = flags;
        this.admin = admin;
        this.overview = overview;
    }

    @GetMapping("/overview")
    @PreAuthorize(MARKETING_READ)
    Overview overview(@RequestParam(required = false) OffsetDateTime from, @RequestParam(required = false) OffsetDateTime to) {
        return overview.overview(from, to);
    }

    @GetMapping("/flags")
    @PreAuthorize(MARKETING_READ)
    List<Flag> flags() {
        return flags.list();
    }

    @PutMapping("/flags/{key}")
    @PreAuthorize(ADMINS_MANAGE)
    Flag setFlag(@AuthenticationPrincipal Jwt actor, @PathVariable String key, @Valid @RequestBody FlagBody body) {
        return admin.set(actor, key, body.enabled());
    }

    @GetMapping("/events/catalog")
    @PreAuthorize(MARKETING_READ)
    List<EventDefinitionView> eventCatalog() {
        return MarketingEvents.all().stream()
                .map(d -> new EventDefinitionView(d.name(), d.version(), d.source(), d.allowedProps().stream().sorted().toList())).toList();
    }
}
