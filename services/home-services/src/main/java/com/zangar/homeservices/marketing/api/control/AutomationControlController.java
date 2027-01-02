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
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;
import com.zangar.homeservices.marketing.application.AutomationModels.AutomationDetail;
import com.zangar.homeservices.marketing.application.AutomationModels.AutomationList;
import com.zangar.homeservices.marketing.application.AutomationModels.AutomationView;
import com.zangar.homeservices.marketing.application.AutomationModels.Definition;
import com.zangar.homeservices.marketing.application.AutomationModels.Preview;
import com.zangar.homeservices.marketing.application.AutomationModels.TriggerView;
import com.zangar.homeservices.marketing.application.AutomationService;
import com.zangar.homeservices.marketing.application.control.AutomationAdminService;

/** Control automation scenarios: definitions, publication, enabling and emergency stop. */
@RestController
class AutomationControlController {
    private static final String BASE = "/api/v1/control/marketing/automations";
    private static final String MARKETING_READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'MARKETING_READ')";
    private static final String MARKETING_WRITE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'MARKETING_WRITE')";
    private static final String MARKETING_APPROVE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'MARKETING_APPROVE')";

    record CreateBody(@NotBlank @Size(max = 120) String name, @NotNull Definition definition) {}

    record DefinitionBody(@NotNull Definition definition) {}

    private final AutomationService automations;
    private final AutomationAdminService admin;

    AutomationControlController(AutomationService automations, AutomationAdminService admin) {
        this.automations = automations;
        this.admin = admin;
    }

    @GetMapping(BASE + "/triggers")
    @PreAuthorize(MARKETING_READ)
    List<TriggerView> triggers() {
        return automations.triggers();
    }

    @GetMapping(BASE)
    @PreAuthorize(MARKETING_READ)
    AutomationList list() {
        return automations.list();
    }

    @PostMapping(BASE)
    @PreAuthorize(MARKETING_WRITE)
    @ResponseStatus(HttpStatus.CREATED)
    AutomationDetail create(@AuthenticationPrincipal Jwt actor, @Valid @RequestBody CreateBody b) {
        return admin.create(actor, b.name(), b.definition());
    }

    @GetMapping(BASE + "/{id}")
    @PreAuthorize(MARKETING_READ)
    AutomationDetail detail(@PathVariable UUID id) {
        return automations.detail(id);
    }

    @PutMapping(BASE + "/{id}/draft")
    @PreAuthorize(MARKETING_WRITE)
    AutomationDetail saveDraft(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody DefinitionBody b) {
        return admin.saveDraft(actor, id, b.definition());
    }

    @PostMapping(BASE + "/{id}/publish")
    @PreAuthorize(MARKETING_APPROVE)
    AutomationDetail publish(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id) {
        return admin.publish(actor, id);
    }

    @PostMapping(BASE + "/{id}/enable")
    @PreAuthorize(MARKETING_APPROVE)
    AutomationView enable(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id) {
        return admin.enable(actor, id);
    }

    @PostMapping(BASE + "/{id}/disable")
    @PreAuthorize(MARKETING_WRITE)
    AutomationView disable(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id) {
        return admin.disable(actor, id);
    }

    @PostMapping(BASE + "/stop-all")
    @PreAuthorize(MARKETING_WRITE)
    AutomationList stopAll(@AuthenticationPrincipal Jwt actor) {
        return admin.emergencyStop(actor, true);
    }

    @PostMapping(BASE + "/resume-all")
    @PreAuthorize(MARKETING_APPROVE)
    AutomationList resumeAll(@AuthenticationPrincipal Jwt actor) {
        return admin.emergencyStop(actor, false);
    }

    @PostMapping(BASE + "/preview")
    @PreAuthorize(MARKETING_WRITE)
    Preview preview(@AuthenticationPrincipal Jwt actor, @Valid @RequestBody DefinitionBody b) {
        return admin.preview(actor, b.definition());
    }

    @PostMapping(BASE + "/{id}/dry-run")
    @PreAuthorize(MARKETING_WRITE)
    Preview dryRun(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id) {
        return admin.dryRun(actor, id);
    }
}
