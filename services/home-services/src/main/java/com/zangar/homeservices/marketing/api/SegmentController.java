package com.zangar.homeservices.marketing.api;

import com.zangar.homeservices.marketing.application.ConsentService;
import com.zangar.homeservices.marketing.application.SegmentService;
import com.zangar.homeservices.web.ControlAudit;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.util.List;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RestController;
import tools.jackson.databind.JsonNode;

/** Customer consent and delivery preferences; Control audience segments (counts only) and consent aggregates. */
@RestController
class SegmentController {
    record SegmentBody(@NotBlank @Size(max = 120) String name, @NotNull JsonNode rule) {}

    record RuleBody(@NotNull JsonNode rule) {}

    record ConsentBody(Boolean push, Boolean sms, Boolean email, @Min(0) @Max(1439) Integer quietStartMinute,
                       @Min(0) @Max(1439) Integer quietEndMinute, @Min(0) @Max(7) Integer maxPerWeek) {}

    private final SegmentService segments;
    private final ConsentService consent;
    private final JdbcClient jdbc;

    SegmentController(SegmentService segments, ConsentService consent, JdbcClient jdbc) {
        this.segments = segments;
        this.consent = consent;
        this.jdbc = jdbc;
    }

    @GetMapping("/api/v1/me/marketing/consent")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ConsentService.Consent myConsent(@AuthenticationPrincipal Jwt jwt) {
        return consent.get(jwt.getSubject());
    }

    @PutMapping("/api/v1/me/marketing/consent")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ConsentService.Consent updateConsent(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody ConsentBody b) {
        return consent.update(jwt.getSubject(), new ConsentService.Update(b.push(), b.sms(), b.email(), b.quietStartMinute(),
                b.quietEndMinute(), b.maxPerWeek()), "app_settings");
    }

    @GetMapping("/api/v1/control/marketing/consent/stats")
    @PreAuthorize("hasAuthority('ROLE_control')")
    List<ConsentService.ChannelStats> consentStats() {
        return consent.stats();
    }

    @GetMapping("/api/v1/control/marketing/segments")
    @PreAuthorize("hasAuthority('ROLE_control')")
    List<SegmentService.SegmentView> list() {
        return segments.list();
    }

    @PostMapping("/api/v1/control/marketing/segments")
    @PreAuthorize("hasAuthority('ROLE_control')")
    @Transactional
    @org.springframework.web.bind.annotation.ResponseStatus(org.springframework.http.HttpStatus.CREATED)
    SegmentService.SegmentView create(@AuthenticationPrincipal Jwt actor, @Valid @RequestBody SegmentBody b) {
        SegmentService.SegmentView v = segments.create(actor.getSubject(), b.name(), b.rule());
        ControlAudit.record(jdbc, actor, "marketing.segment.create", v.id());
        return v;
    }

    @PostMapping("/api/v1/control/marketing/segments/preview")
    @PreAuthorize("hasAuthority('ROLE_control')")
    SegmentService.Estimate preview(@Valid @RequestBody RuleBody b) {
        return segments.preview(b.rule());
    }

    @GetMapping("/api/v1/control/marketing/segments/{id}/estimate")
    @PreAuthorize("hasAuthority('ROLE_control')")
    SegmentService.Estimate estimate(@PathVariable UUID id) {
        return segments.estimate(id);
    }

    @PostMapping("/api/v1/control/marketing/segments/{id}/deactivate")
    @PreAuthorize("hasAuthority('ROLE_control')")
    @Transactional
    SegmentService.SegmentView deactivate(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id) {
        SegmentService.SegmentView v = segments.deactivate(id);
        ControlAudit.record(jdbc, actor, "marketing.segment.deactivate", id);
        return v;
    }
}
