package com.zangar.homeservices.onboarding.api;

import com.zangar.homeservices.media.domain.PhotoStorage;
import com.zangar.homeservices.onboarding.application.LogoImage;
import com.zangar.homeservices.onboarding.application.OnboardingService;
import com.zangar.homeservices.web.ApiException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import java.io.IOException;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;
import static com.zangar.homeservices.onboarding.application.OnboardingModels.*;

@RestController
@RequestMapping("/api/v1")
public class OnboardingController {
    private static final String BUSINESS_CLIENT = "hasAuthority('ROLE_business_applicant')";
    private static final String CONTROL = "hasAuthority('ROLE_control')";
    private final OnboardingService service;

    public OnboardingController(OnboardingService service) {
        this.service = service;
    }

    @GetMapping("/business-onboarding")
    @PreAuthorize(BUSINESS_CLIENT)
    Application current(@AuthenticationPrincipal Jwt jwt) {
        var roles = jwt.getClaimAsStringList("roles");
        return service.current(jwt.getSubject(), roles != null && roles.contains("business"));
    }

    @GetMapping("/business-onboarding/setup")
    @PreAuthorize(BUSINESS_CLIENT)
    Setup setup() {
        return service.setup();
    }

    @PutMapping("/business-onboarding/representative")
    @PreAuthorize(BUSINESS_CLIENT)
    Application representative(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody Representative representative) {
        return service.saveRepresentative(jwt.getSubject(), representative);
    }

    @PutMapping("/business-onboarding/company")
    @PreAuthorize(BUSINESS_CLIENT)
    Application company(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody Company company) {
        return service.saveCompany(jwt.getSubject(), company);
    }

    @PutMapping("/business-onboarding/profile")
    @PreAuthorize(BUSINESS_CLIENT)
    Application profile(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody Profile profile) {
        return service.saveProfile(jwt.getSubject(), profile);
    }

    @PostMapping("/business-onboarding/edit")
    @PreAuthorize(BUSINESS_CLIENT)
    Application edit(@AuthenticationPrincipal Jwt jwt) {
        return service.edit(jwt.getSubject());
    }

    @PostMapping("/business-onboarding/submit")
    @PreAuthorize(BUSINESS_CLIENT)
    Application submit(@AuthenticationPrincipal Jwt jwt, @RequestHeader("Idempotency-Key") UUID key) {
        return service.submit(jwt.getSubject(), key);
    }

    @PutMapping(value = "/business-onboarding/logo", consumes = {"image/png", "image/jpeg", "application/octet-stream"})
    @PreAuthorize(BUSINESS_CLIENT)
    Application putLogo(@AuthenticationPrincipal Jwt jwt, HttpServletRequest request) throws IOException {
        return service.putLogo(jwt.getSubject(), request.getInputStream().readNBytes(LogoImage.MAX_BYTES + 1));
    }

    @DeleteMapping("/business-onboarding/logo")
    @PreAuthorize(BUSINESS_CLIENT)
    Application removeLogo(@AuthenticationPrincipal Jwt jwt) {
        return service.removeLogo(jwt.getSubject());
    }

    @GetMapping("/business-onboarding/logo")
    @PreAuthorize(BUSINESS_CLIENT)
    PhotoStorage.UploadTarget logo(@AuthenticationPrincipal Jwt jwt) {
        return service.logo(jwt.getSubject());
    }

    @GetMapping("/control/business-applications")
    @PreAuthorize(CONTROL)
    List<Application> queue(@RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "50") int size) {
        if (page < 0 || size < 1 || size > 100) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Invalid applications page");
        }
        return service.queue(page, size);
    }

    @GetMapping("/control/business-applications/{id}")
    @PreAuthorize(CONTROL)
    Application application(@PathVariable UUID id) {
        return service.application(id);
    }

    @GetMapping("/control/business-applications/{id}/history")
    @PreAuthorize(CONTROL)
    List<Event> history(@PathVariable UUID id) {
        return service.history(id);
    }

    @GetMapping("/control/business-applications/{id}/logo")
    @PreAuthorize(CONTROL)
    PhotoStorage.UploadTarget controlLogo(@PathVariable UUID id) {
        return service.controlLogo(id);
    }

    @PostMapping("/control/business-applications/{id}/decision")
    @PreAuthorize(CONTROL)
    Application moderate(@PathVariable UUID id, @AuthenticationPrincipal Jwt jwt, @Valid @RequestBody Decision input) {
        return service.moderate(id, jwt.getSubject(), input);
    }
}
