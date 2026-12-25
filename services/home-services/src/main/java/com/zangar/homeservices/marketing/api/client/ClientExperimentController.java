package com.zangar.homeservices.marketing.api.client;

import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RestController;
import com.zangar.homeservices.marketing.application.ExperimentService;

/** The app asks which experiment variant it is in. */
@RestController
class ClientExperimentController {
    record Assignment(String variant) {}

    private final ExperimentService experiments;

    ClientExperimentController(ExperimentService experiments) {
        this.experiments = experiments;
    }

    @PostMapping("/api/v1/me/marketing/experiments/{key}/assignment")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    Assignment assign(@AuthenticationPrincipal Jwt jwt, @PathVariable String key) {
        return new Assignment(experiments.assign(jwt.getSubject(), key));
    }
}
