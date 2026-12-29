package com.zangar.homeservices.onboarding.api.control;

import com.zangar.homeservices.media.domain.PhotoStorage;
import com.zangar.homeservices.onboarding.application.OnboardingModels.*;
import com.zangar.homeservices.onboarding.application.control.ApplicationReviewService;
import com.zangar.homeservices.web.ApiException;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** Control moderation of business applications. */
@RestController
@RequestMapping("/api/v1")
class ControlBusinessApplicationController {
    private static final String PARTNERS_MANAGE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'PARTNERS_MANAGE')";
    private final ApplicationReviewService service;

    ControlBusinessApplicationController(ApplicationReviewService service) {
        this.service = service;
    }

    @GetMapping("/control/business-applications")
    @PreAuthorize(PARTNERS_MANAGE)
    List<Application> queue(@RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "50") int size) {
        if (page < 0 || size < 1 || size > 100) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Invalid applications page");
        }
        return service.queue(page, size);
    }

    @GetMapping("/control/business-applications/{id}")
    @PreAuthorize(PARTNERS_MANAGE)
    Application application(@PathVariable UUID id) {
        return service.application(id);
    }

    @GetMapping("/control/business-applications/{id}/history")
    @PreAuthorize(PARTNERS_MANAGE)
    List<Event> history(@PathVariable UUID id) {
        return service.history(id);
    }

    @GetMapping("/control/business-applications/{id}/logo")
    @PreAuthorize(PARTNERS_MANAGE)
    PhotoStorage.UploadTarget controlLogo(@PathVariable UUID id) {
        return service.controlLogo(id);
    }

    @PostMapping("/control/business-applications/{id}/decision")
    @PreAuthorize(PARTNERS_MANAGE)
    Application moderate(@PathVariable UUID id, @AuthenticationPrincipal Jwt jwt, @Valid @RequestBody Decision input) {
        return service.moderate(id, jwt.getSubject(), input);
    }
}
