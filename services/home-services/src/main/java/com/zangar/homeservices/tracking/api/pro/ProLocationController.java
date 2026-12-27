package com.zangar.homeservices.tracking.api.pro;

import com.zangar.homeservices.tracking.application.pro.ProLocationService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
class ProLocationController {
    record Location(@NotNull @DecimalMin("-90") @DecimalMax("90") Double latitude,
                    @NotNull @DecimalMin("-180") @DecimalMax("180") Double longitude,
                    @Min(0) @Max(100000) Integer accuracyMeters) {}

    private final ProLocationService locations;

    ProLocationController(ProLocationService locations) { this.locations = locations; }

    @PutMapping("/api/v1/pro/jobs/{id}/location")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    void share(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody Location location) {
        locations.share(jwt.getSubject(), id, location.latitude(), location.longitude(), location.accuracyMeters());
    }

    @DeleteMapping("/api/v1/pro/jobs/{id}/location")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    void stop(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        locations.stop(jwt.getSubject(), id);
    }
}
