package com.zangar.homeservices.marketing.api.pro;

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
import com.zangar.homeservices.marketing.application.ConsentModels.Membership;
import com.zangar.homeservices.marketing.application.ConsentModels.Update;
import com.zangar.homeservices.marketing.application.ConsentService;
import com.zangar.homeservices.marketing.domain.Audience;

/** The specialist's own marketing consent, independent of any consent the same account gave as a customer. */
@RestController
class ProConsentController {
    record ConsentBody(Boolean push, @Min(0) @Max(1439) Integer quietStartMinute,
                       @Min(0) @Max(1439) Integer quietEndMinute, @Min(0) @Max(7) Integer maxPerWeek,
                       @Valid Membership membership) {}

    private final ConsentService consent;

    ProConsentController(ConsentService consent) {
        this.consent = consent;
    }

    @GetMapping("/api/v1/pro/marketing/consent")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    Consent myConsent(@AuthenticationPrincipal Jwt jwt) {
        return consent.get(Audience.PRO, jwt.getSubject());
    }

    @PutMapping("/api/v1/pro/marketing/consent")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    Consent updateConsent(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody ConsentBody b) {
        return consent.update(Audience.PRO, jwt.getSubject(),
                new Update(b.push(), null, null, b.quietStartMinute(), b.quietEndMinute(), b.maxPerWeek()), b.membership(), "app_settings");
    }
}
