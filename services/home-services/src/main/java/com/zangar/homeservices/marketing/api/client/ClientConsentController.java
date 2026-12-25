package com.zangar.homeservices.marketing.api.client;

import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RestController;
import com.zangar.homeservices.marketing.application.ConsentModels.Consent;
import com.zangar.homeservices.marketing.application.ConsentModels.Update;
import com.zangar.homeservices.marketing.application.ConsentService;

/** The customer's own marketing consent and delivery preferences. */
@RestController
class ClientConsentController {
    record ConsentBody(Boolean push, Boolean sms, Boolean email, @Min(0) @Max(1439) Integer quietStartMinute,
                       @Min(0) @Max(1439) Integer quietEndMinute, @Min(0) @Max(7) Integer maxPerWeek) {}

    private final ConsentService consent;

    ClientConsentController(ConsentService consent) {
        this.consent = consent;
    }

    @GetMapping("/api/v1/me/marketing/consent")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    Consent myConsent(@AuthenticationPrincipal Jwt jwt) {
        return consent.get(jwt.getSubject());
    }

    @PutMapping("/api/v1/me/marketing/consent")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    Consent updateConsent(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody ConsentBody b) {
        return consent.update(jwt.getSubject(), new Update(b.push(), b.sms(), b.email(), b.quietStartMinute(),
                b.quietEndMinute(), b.maxPerWeek()), "app_settings");
    }
}
