package com.zangar.homeservices.marketing.api.client;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;
import com.zangar.homeservices.marketing.application.AttributionService;

/** The app reports how a customer arrived. */
@RestController
class ClientAttributionController {
    record TouchBody(@NotBlank @Size(max = 40) String source, @Size(max = 40) String medium, UUID campaign) {}

    private final AttributionService attribution;

    ClientAttributionController(AttributionService attribution) {
        this.attribution = attribution;
    }

    @PostMapping("/api/v1/me/marketing/attribution")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    void touch(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody TouchBody b) {
        attribution.touch(jwt.getSubject(), b.source(), b.medium(), b.campaign());
    }
}
