package com.zangar.homeservices.marketing.api.control;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;
import tools.jackson.databind.JsonNode;
import com.zangar.homeservices.marketing.application.ConsentModels.ChannelStats;
import com.zangar.homeservices.marketing.application.ConsentService;
import com.zangar.homeservices.marketing.application.SegmentModels.AudienceCount;
import com.zangar.homeservices.marketing.application.SegmentModels.Estimate;
import com.zangar.homeservices.marketing.application.SegmentModels.SegmentView;
import com.zangar.homeservices.marketing.application.SegmentService;
import com.zangar.homeservices.marketing.application.control.SegmentAdminService;
import com.zangar.homeservices.marketing.domain.Audience;

/** Control audience segments (counts only) and consent aggregates. */
@RestController
class SegmentControlController {
    private static final String MARKETING_WRITE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'MARKETING_WRITE')";
    private static final String MARKETING_READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'MARKETING_READ')";

    record SegmentBody(@NotBlank @Size(max = 120) String name, @NotNull JsonNode rule, Audience audience) {}

    record RuleBody(@NotNull JsonNode rule, Audience audience) {}

    private final SegmentService segments;
    private final SegmentAdminService admin;
    private final ConsentService consent;

    SegmentControlController(SegmentService segments, SegmentAdminService admin, ConsentService consent) {
        this.segments = segments;
        this.admin = admin;
        this.consent = consent;
    }

    @GetMapping("/api/v1/control/marketing/consent/stats")
    @PreAuthorize(MARKETING_READ)
    List<ChannelStats> consentStats(@RequestParam(defaultValue = "CLIENT") Audience audience) {
        return consent.stats(audience);
    }

    @GetMapping("/api/v1/control/marketing/audiences")
    @PreAuthorize(MARKETING_READ)
    List<AudienceCount> audiences() {
        return segments.audiences();
    }

    @GetMapping("/api/v1/control/marketing/segments")
    @PreAuthorize(MARKETING_READ)
    List<SegmentView> list() {
        return segments.list();
    }

    @PostMapping("/api/v1/control/marketing/segments")
    @PreAuthorize(MARKETING_WRITE)
    @ResponseStatus(HttpStatus.CREATED)
    SegmentView create(@AuthenticationPrincipal Jwt actor, @Valid @RequestBody SegmentBody b) {
        return admin.create(actor, orClient(b.audience()), b.name(), b.rule());
    }

    @PostMapping("/api/v1/control/marketing/segments/preview")
    @PreAuthorize(MARKETING_WRITE)
    Estimate preview(@Valid @RequestBody RuleBody b) {
        return segments.preview(orClient(b.audience()), b.rule());
    }

    @GetMapping("/api/v1/control/marketing/segments/{id}/estimate")
    @PreAuthorize(MARKETING_READ)
    Estimate estimate(@PathVariable UUID id) {
        return segments.estimate(id);
    }

    @PostMapping("/api/v1/control/marketing/segments/{id}/deactivate")
    @PreAuthorize(MARKETING_WRITE)
    SegmentView deactivate(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id) {
        return admin.deactivate(actor, id);
    }

    private static Audience orClient(Audience audience) {
        return audience == null ? Audience.CLIENT : audience;
    }
}
