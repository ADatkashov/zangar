package com.zangar.homeservices.marketing.api;

import com.zangar.homeservices.marketing.application.AttributionService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import java.time.OffsetDateTime;
import java.util.UUID;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/** The app reports how a customer arrived; Control reads first/last-touch aggregates. */
@RestController
class AttributionController {
    record TouchBody(@NotBlank @Size(max = 40) String source, @Size(max = 40) String medium, UUID campaign) {}

    private final AttributionService attribution;

    AttributionController(AttributionService attribution) {
        this.attribution = attribution;
    }

    @PostMapping("/api/v1/me/marketing/attribution")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    void touch(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody TouchBody b) {
        attribution.touch(jwt.getSubject(), b.source(), b.medium(), b.campaign());
    }

    @GetMapping("/api/v1/control/marketing/attribution/summary")
    @PreAuthorize("hasAuthority('ROLE_control')")
    AttributionService.Summary summary(@RequestParam(defaultValue = "last_touch") String model,
                                       @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE_TIME) OffsetDateTime from,
                                       @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE_TIME) OffsetDateTime to) {
        return attribution.summary(model, from, to);
    }
}
