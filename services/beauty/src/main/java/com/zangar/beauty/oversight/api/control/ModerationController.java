package com.zangar.beauty.oversight.api.control;

import com.zangar.beauty.shared.Routed;
import com.zangar.beauty.oversight.application.ModerationService;
import com.zangar.beauty.oversight.domain.ModerationTarget;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import java.util.UUID;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RestController;

/** Suspend and restore salons, specialists and services. A suspension needs a reason. */
@RestController
public class ModerationController {
    private static final String WRITE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'CATALOG_WRITE')";

    private final ModerationService moderation;

    public ModerationController(ModerationService moderation) { this.moderation = moderation; }

    public record Suspension(@NotBlank @Size(max = 500) String reason) {}

    public record Restoration(@Size(max = 500) String reason) {}

    @PostMapping("/api/v1/control/partners/{id}/suspend")
    @Routed(Routed.By.SALON)
    @PreAuthorize(WRITE)
    ResponseEntity<Void> suspendPartner(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody Suspension body) {
        moderation.suspend(jwt, ModerationTarget.PARTNER, id, body.reason());
        return ResponseEntity.noContent().build();
    }

    @PostMapping("/api/v1/control/partners/{id}/restore")
    @Routed(Routed.By.SALON)
    @PreAuthorize(WRITE)
    ResponseEntity<Void> restorePartner(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id,
            @Valid @RequestBody(required = false) Restoration body) {
        moderation.restore(jwt, ModerationTarget.PARTNER, id, body == null ? null : body.reason());
        return ResponseEntity.noContent().build();
    }

    @PostMapping("/api/v1/control/specialists/{id}/suspend")
    @Routed(Routed.By.EMPLOYEE)
    @PreAuthorize(WRITE)
    ResponseEntity<Void> suspendSpecialist(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody Suspension body) {
        moderation.suspend(jwt, ModerationTarget.SPECIALIST, id, body.reason());
        return ResponseEntity.noContent().build();
    }

    @PostMapping("/api/v1/control/specialists/{id}/restore")
    @Routed(Routed.By.EMPLOYEE)
    @PreAuthorize(WRITE)
    ResponseEntity<Void> restoreSpecialist(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id,
            @Valid @RequestBody(required = false) Restoration body) {
        moderation.restore(jwt, ModerationTarget.SPECIALIST, id, body == null ? null : body.reason());
        return ResponseEntity.noContent().build();
    }

    @PostMapping("/api/v1/control/services/{id}/suspend")
    @Routed(Routed.By.SERVICE)
    @PreAuthorize(WRITE)
    ResponseEntity<Void> suspendService(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody Suspension body) {
        moderation.suspend(jwt, ModerationTarget.SERVICE, id, body.reason());
        return ResponseEntity.noContent().build();
    }

    @PostMapping("/api/v1/control/services/{id}/restore")
    @Routed(Routed.By.SERVICE)
    @PreAuthorize(WRITE)
    ResponseEntity<Void> restoreService(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id,
            @Valid @RequestBody(required = false) Restoration body) {
        moderation.restore(jwt, ModerationTarget.SERVICE, id, body == null ? null : body.reason());
        return ResponseEntity.noContent().build();
    }
}
