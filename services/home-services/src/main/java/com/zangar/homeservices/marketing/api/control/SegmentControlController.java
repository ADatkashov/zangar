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
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;
import tools.jackson.databind.JsonNode;
import com.zangar.homeservices.marketing.application.ConsentModels.ChannelStats;
import com.zangar.homeservices.marketing.application.ConsentService;
import com.zangar.homeservices.marketing.application.SegmentModels.Estimate;
import com.zangar.homeservices.marketing.application.SegmentModels.SegmentView;
import com.zangar.homeservices.marketing.application.SegmentService;
import com.zangar.homeservices.marketing.application.control.SegmentAdminService;

/** Control audience segments (counts only) and consent aggregates. */
@RestController
class SegmentControlController {
    record SegmentBody(@NotBlank @Size(max = 120) String name, @NotNull JsonNode rule) {}

    record RuleBody(@NotNull JsonNode rule) {}

    private final SegmentService segments;
    private final SegmentAdminService admin;
    private final ConsentService consent;

    SegmentControlController(SegmentService segments, SegmentAdminService admin, ConsentService consent) {
        this.segments = segments;
        this.admin = admin;
        this.consent = consent;
    }

    @GetMapping("/api/v1/control/marketing/consent/stats")
    @PreAuthorize("hasAuthority('ROLE_control')")
    List<ChannelStats> consentStats() {
        return consent.stats();
    }

    @GetMapping("/api/v1/control/marketing/segments")
    @PreAuthorize("hasAuthority('ROLE_control')")
    List<SegmentView> list() {
        return segments.list();
    }

    @PostMapping("/api/v1/control/marketing/segments")
    @PreAuthorize("hasAuthority('ROLE_control')")
    @ResponseStatus(HttpStatus.CREATED)
    SegmentView create(@AuthenticationPrincipal Jwt actor, @Valid @RequestBody SegmentBody b) {
        return admin.create(actor, b.name(), b.rule());
    }

    @PostMapping("/api/v1/control/marketing/segments/preview")
    @PreAuthorize("hasAuthority('ROLE_control')")
    Estimate preview(@Valid @RequestBody RuleBody b) {
        return segments.preview(b.rule());
    }

    @GetMapping("/api/v1/control/marketing/segments/{id}/estimate")
    @PreAuthorize("hasAuthority('ROLE_control')")
    Estimate estimate(@PathVariable UUID id) {
        return segments.estimate(id);
    }

    @PostMapping("/api/v1/control/marketing/segments/{id}/deactivate")
    @PreAuthorize("hasAuthority('ROLE_control')")
    SegmentView deactivate(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id) {
        return admin.deactivate(actor, id);
    }
}
