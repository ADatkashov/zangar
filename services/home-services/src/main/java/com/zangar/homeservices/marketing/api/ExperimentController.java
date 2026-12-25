package com.zangar.homeservices.marketing.api;

import com.zangar.homeservices.marketing.application.ExperimentService;
import com.zangar.homeservices.web.ControlAudit;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/** Control manages A/B experiments; the app asks which variant it is in. */
@RestController
class ExperimentController {
    record CreateBody(@NotBlank String key, @NotBlank @Size(max = 120) String name, UUID campaignId,
                      @NotNull List<ExperimentService.Variant> variants, Integer minSample) {}

    record Assignment(String variant) {}

    private final ExperimentService experiments;
    private final JdbcClient jdbc;

    ExperimentController(ExperimentService experiments, JdbcClient jdbc) {
        this.experiments = experiments;
        this.jdbc = jdbc;
    }

    @PostMapping("/api/v1/me/marketing/experiments/{key}/assignment")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    Assignment assign(@AuthenticationPrincipal Jwt jwt, @PathVariable String key) {
        return new Assignment(experiments.assign(jwt.getSubject(), key));
    }

    @GetMapping("/api/v1/control/marketing/experiments")
    @PreAuthorize("hasAuthority('ROLE_control')")
    List<ExperimentService.ExperimentView> list() {
        return experiments.list();
    }

    @PostMapping("/api/v1/control/marketing/experiments")
    @PreAuthorize("hasAuthority('ROLE_control')")
    @Transactional
    @ResponseStatus(HttpStatus.CREATED)
    ExperimentService.ExperimentView create(@AuthenticationPrincipal Jwt actor, @Valid @RequestBody CreateBody b) {
        ExperimentService.ExperimentView v = experiments.create(actor.getSubject(), b.key(), b.name(), b.campaignId(), b.variants(), b.minSample());
        ControlAudit.record(jdbc, actor, "marketing.experiment.create", v.id().toString());
        return v;
    }

    @PostMapping("/api/v1/control/marketing/experiments/{id}/start")
    @PreAuthorize("hasAuthority('ROLE_control')")
    @Transactional
    ExperimentService.ExperimentView start(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id) {
        ExperimentService.ExperimentView v = experiments.start(id);
        ControlAudit.record(jdbc, actor, "marketing.experiment.start", id.toString());
        return v;
    }

    @PostMapping("/api/v1/control/marketing/experiments/{id}/stop")
    @PreAuthorize("hasAuthority('ROLE_control')")
    @Transactional
    ExperimentService.ExperimentView stop(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id) {
        ExperimentService.ExperimentView v = experiments.stop(id);
        ControlAudit.record(jdbc, actor, "marketing.experiment.stop", id.toString());
        return v;
    }

    @GetMapping("/api/v1/control/marketing/experiments/{id}/results")
    @PreAuthorize("hasAuthority('ROLE_control')")
    ExperimentService.Results results(@PathVariable UUID id) {
        return experiments.results(id);
    }
}
