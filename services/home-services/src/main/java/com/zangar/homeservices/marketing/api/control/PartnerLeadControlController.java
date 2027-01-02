package com.zangar.homeservices.marketing.api.control;

import com.zangar.homeservices.marketing.application.PartnerLeadModels.FunnelReport;
import com.zangar.homeservices.marketing.application.PartnerLeadModels.LeadDetail;
import com.zangar.homeservices.marketing.application.PartnerLeadModels.LeadFilter;
import com.zangar.homeservices.marketing.application.PartnerLeadModels.LeadInput;
import com.zangar.homeservices.marketing.application.PartnerLeadModels.LeadSummary;
import com.zangar.homeservices.marketing.application.PartnerLeadModels.RetentionView;
import com.zangar.homeservices.marketing.application.PartnerRetentionSweeper;
import com.zangar.homeservices.marketing.application.control.PartnerFunnelService;
import com.zangar.homeservices.marketing.application.control.PartnerLeadService;
import com.zangar.homeservices.marketing.domain.PartnerFunnel.Stage;
import com.zangar.homeservices.web.ControlPage;
import com.zangar.homeservices.web.ControlQuery;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.util.UUID;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/** Partner acquisition CRM. PARTNER_LEADS for every operation: the responses carry business contacts. */
@RestController
@RequestMapping("/api/v1/control/marketing/partner-leads")
class PartnerLeadControlController {
    private static final String PARTNER_LEADS = "hasAuthority('ROLE_control') and @operators.can(authentication, 'PARTNER_LEADS')";
    private static final String SUBJECT = "^[A-Za-z0-9._:-]{1,128}$";

    record LeadBody(
            @NotBlank @Pattern(regexp = "company|service_organisation|beauty_salon|individual_specialist") String type,
            @NotBlank @Pattern(regexp = "home-services|beauty") String direction,
            @NotBlank @Pattern(regexp = "^[a-z][a-z-]{1,39}$") String city,
            @NotBlank @Pattern(regexp = "inbound_request|referral|partner_recommendation|website|event|field_visit|public_business_listing|other") String source,
            @Pattern(regexp = SUBJECT) String managerSubject,
            @Size(max = 120) String organisationName,
            @NotBlank @Size(max = 120) String contactName,
            @Pattern(regexp = "^(?=.{7,20}$)(?=(?:[^0-9]*[0-9]){5})\\+?[0-9 ()-]+$") String contactPhone,
            @Email @Size(min = 3, max = 254) String contactEmail,
            @NotBlank @Size(max = 500) String consentNote,
            @Size(max = 200) String nextAction,
            LocalDate nextActionDue, LocalDate retentionUntil) {
        LeadInput toInput() {
            return new LeadInput(type, direction, city, source, managerSubject, ControlQuery.blankToNull(organisationName),
                    contactName.strip(), ControlQuery.blankToNull(contactPhone), ControlQuery.blankToNull(contactEmail),
                    consentNote.strip(), ControlQuery.blankToNull(nextAction), nextActionDue, retentionUntil);
        }
    }

    record StageBody(@NotNull Stage stage,
            @Pattern(regexp = "not_interested|no_response|terms|competitor|not_eligible|duplicate|objected_to_contact|other") String lostReason) {}

    record ContactBody(@NotBlank @Pattern(regexp = "phone|email|messenger|meeting|other") String channel,
            @NotBlank @Pattern(regexp = "no_answer|reached|interested|not_interested|follow_up") String outcome) {}

    record LinksBody(UUID applicationId, UUID partnerId) {}

    private final PartnerLeadService leads;
    private final PartnerFunnelService funnel;

    private final PartnerRetentionSweeper retention;

    PartnerLeadControlController(PartnerLeadService leads, PartnerFunnelService funnel, PartnerRetentionSweeper retention) {
        this.retention = retention;
        this.leads = leads;
        this.funnel = funnel;
    }

    /** The retention rules in force and what they have removed. */
    @GetMapping("/retention")
    @PreAuthorize(PARTNER_LEADS)
    RetentionView retention() {
        return retention.view();
    }

    /** No text search on purpose: a name or phone in a query string would end up in access logs. */
    @GetMapping
    @PreAuthorize(PARTNER_LEADS)
    ControlPage<LeadSummary> list(@RequestParam(required = false) Stage stage, @RequestParam(required = false) String direction,
            @RequestParam(required = false) String city, @RequestParam(required = false) String source,
            @RequestParam(required = false) String manager,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate dueBy,
            @RequestParam(defaultValue = "false") boolean retentionDue,
            @RequestParam(defaultValue = "50") int limit, @RequestParam(defaultValue = "0") int offset) {
        return leads.page(new LeadFilter(stage, direction, city, source, manager, dueBy, retentionDue), limit, offset);
    }

    @GetMapping("/funnel")
    @PreAuthorize(PARTNER_LEADS)
    FunnelReport funnel(@RequestParam(required = false) String direction, @RequestParam(required = false) String city,
            @RequestParam(required = false) String source,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE_TIME) OffsetDateTime from,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE_TIME) OffsetDateTime to) {
        return funnel.report(direction, city, source, from, to);
    }

    @PostMapping
    @PreAuthorize(PARTNER_LEADS)
    @ResponseStatus(HttpStatus.CREATED)
    LeadDetail create(@AuthenticationPrincipal Jwt actor, @Valid @RequestBody LeadBody body) {
        return leads.create(actor, body.toInput());
    }

    @GetMapping("/{id}")
    @PreAuthorize(PARTNER_LEADS)
    LeadDetail get(@PathVariable UUID id) {
        return leads.get(id);
    }

    @PutMapping("/{id}")
    @PreAuthorize(PARTNER_LEADS)
    LeadDetail update(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody LeadBody body) {
        return leads.update(actor, id, body.toInput());
    }

    @PostMapping("/{id}/stage")
    @PreAuthorize(PARTNER_LEADS)
    LeadDetail stage(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody StageBody body) {
        return leads.move(actor, id, body.stage(), body.lostReason());
    }

    @PostMapping("/{id}/contacts")
    @PreAuthorize(PARTNER_LEADS)
    LeadDetail contact(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody ContactBody body) {
        return leads.contact(actor, id, body.channel(), body.outcome());
    }

    @PutMapping("/{id}/links")
    @PreAuthorize(PARTNER_LEADS)
    LeadDetail links(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody LinksBody body) {
        return leads.link(actor, id, body.applicationId(), body.partnerId());
    }

    @PostMapping("/{id}/erase")
    @PreAuthorize(PARTNER_LEADS)
    LeadDetail erase(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id) {
        return leads.erase(actor, id);
    }
}
