package com.zangar.homeservices.marketing.api.client;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;
import com.zangar.homeservices.marketing.application.ReferralModels.MyReferral;
import com.zangar.homeservices.marketing.application.ReferralService;
import com.zangar.homeservices.marketing.application.client.PromoCodeEntryService;

/** The customer's own referral code and attaching to someone else's. */
@RestController
class ClientReferralController {
    record AttachBody(@NotBlank @Size(max = 16) String code) {}

    private final ReferralService referrals;
    private final PromoCodeEntryService codes;

    ClientReferralController(ReferralService referrals, PromoCodeEntryService codes) {
        this.referrals = referrals;
        this.codes = codes;
    }

    @GetMapping("/api/v1/me/marketing/referral")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    MyReferral mine(@AuthenticationPrincipal Jwt jwt) {
        return referrals.mine(jwt.getSubject());
    }

    @PostMapping("/api/v1/me/marketing/referral/attach")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    void attach(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody AttachBody body) {
        codes.attachReferral(jwt.getSubject(), body.code());
    }
}
