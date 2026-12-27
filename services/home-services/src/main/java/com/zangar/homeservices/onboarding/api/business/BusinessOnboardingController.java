package com.zangar.homeservices.onboarding.api.business;

import com.zangar.homeservices.media.domain.PhotoStorage;
import com.zangar.homeservices.onboarding.application.OnboardingModels.*;
import com.zangar.homeservices.onboarding.application.business.ApplicantOnboardingService;
import com.zangar.homeservices.onboarding.domain.LogoImage;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import java.io.IOException;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** A business applicant's own onboarding application. */
@RestController
@RequestMapping("/api/v1")
class BusinessOnboardingController {
    private static final String BUSINESS_CLIENT = "hasAuthority('ROLE_business_applicant')";
    private final ApplicantOnboardingService service;

    BusinessOnboardingController(ApplicantOnboardingService service) {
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
}
