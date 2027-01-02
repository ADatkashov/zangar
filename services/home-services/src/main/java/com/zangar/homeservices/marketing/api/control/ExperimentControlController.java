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
import com.zangar.homeservices.marketing.application.ExperimentModels.ExperimentView;
import com.zangar.homeservices.marketing.application.ExperimentService;
import com.zangar.homeservices.marketing.application.control.ExperimentAdminService;
import com.zangar.homeservices.marketing.domain.ExperimentRules.Results;
import com.zangar.homeservices.marketing.domain.ExperimentRules.Variant;

/** Control manages A/B experiments. */
@RestController
class ExperimentControlController {
    private static final String MARKETING_WRITE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'MARKETING_WRITE')";
    private static final String MARKETING_READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'MARKETING_READ')";

    record CreateBody(@NotBlank String key, @NotBlank @Size(max = 120) String name, UUID campaignId,
                      @NotNull List<Variant> variants, Integer minSample) {}

    private final ExperimentService experiments;
    private final ExperimentAdminService admin;

    ExperimentControlController(ExperimentService experiments, ExperimentAdminService admin) {
        this.experiments = experiments;
        this.admin = admin;
    }

    @GetMapping("/api/v1/control/marketing/experiments")
    @PreAuthorize(MARKETING_READ)
    List<ExperimentView> list() {
        return experiments.list();
    }

    @PostMapping("/api/v1/control/marketing/experiments")
    @PreAuthorize(MARKETING_WRITE)
    @ResponseStatus(HttpStatus.CREATED)
    ExperimentView create(@AuthenticationPrincipal Jwt actor, @Valid @RequestBody CreateBody b) {
        return admin.create(actor, b.key(), b.name(), b.campaignId(), b.variants(), b.minSample());
    }

    @PostMapping("/api/v1/control/marketing/experiments/{id}/start")
    @PreAuthorize(MARKETING_WRITE)
    ExperimentView start(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id) {
        return admin.start(actor, id);
    }

    @PostMapping("/api/v1/control/marketing/experiments/{id}/stop")
    @PreAuthorize(MARKETING_WRITE)
    ExperimentView stop(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id) {
        return admin.stop(actor, id);
    }

    @GetMapping("/api/v1/control/marketing/experiments/{id}/results")
    @PreAuthorize(MARKETING_READ)
    Results results(@PathVariable UUID id) {
        return experiments.results(id);
    }
}
