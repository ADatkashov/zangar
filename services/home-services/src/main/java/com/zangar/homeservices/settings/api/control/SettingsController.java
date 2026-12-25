package com.zangar.homeservices.settings.api.control;

import com.zangar.homeservices.settings.application.IntegrationsService;
import com.zangar.homeservices.settings.application.IntegrityCheckService;
import com.zangar.homeservices.settings.application.IntegrationModels.Integrations;
import com.zangar.homeservices.settings.application.IntegrityCheckService.Result;
import com.zangar.homeservices.settings.application.MaintenanceModels.State;
import com.zangar.homeservices.settings.application.MaintenanceService;
import com.zangar.homeservices.settings.application.NotificationSettingsModels.Settings;
import com.zangar.homeservices.settings.application.NotificationSettingsService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.time.OffsetDateTime;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/**
 * Control settings read models and maintenance controls (slots 112, 115, 117). Reads need role control; changing the
 * maintenance state is audited in control_configuration_event and is limited to super_admin operators.
 */
@RestController
@RequestMapping("/api/v1/control/settings")
class SettingsController {
    record ModeBody(@NotNull Boolean enabled, @Size(max = 300) String message) {}

    record WindowBody(@NotNull OffsetDateTime startsAt, @NotNull OffsetDateTime endsAt, @NotNull String reason) {}

    private static final String READ = "hasAuthority('ROLE_control')";
    private static final String MANAGE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'ADMINS_MANAGE')";

    private final NotificationSettingsService notifications;
    private final IntegrationsService integrations;
    private final MaintenanceService maintenance;
    private final IntegrityCheckService integrity;

    SettingsController(NotificationSettingsService notifications, IntegrationsService integrations, MaintenanceService maintenance,
                       IntegrityCheckService integrity) {
        this.notifications = notifications;
        this.integrations = integrations;
        this.maintenance = maintenance;
        this.integrity = integrity;
    }

    @GetMapping("/notifications")
    @PreAuthorize(READ)
    Settings notifications(@RequestParam(required = false) String app, @RequestParam(required = false) String category,
                                                       @RequestParam(required = false) String q, @RequestParam(defaultValue = "0") int offset,
                                                       @RequestParam(defaultValue = "20") int limit) {
        return notifications.settings(app, category, q, offset, limit);
    }

    @GetMapping("/integrations")
    @PreAuthorize(READ)
    Integrations integrations() {
        return integrations.integrations();
    }

    @GetMapping("/maintenance")
    @PreAuthorize(READ)
    State maintenance() {
        return maintenance.state();
    }

    @PutMapping("/maintenance/mode")
    @PreAuthorize(MANAGE)
    @Transactional
    State setMode(@AuthenticationPrincipal Jwt actor, @Valid @RequestBody ModeBody body) {
        return maintenance.setMode(actor, body.enabled(), body.message());
    }

    @PutMapping("/maintenance/window")
    @PreAuthorize(MANAGE)
    @Transactional
    State setWindow(@AuthenticationPrincipal Jwt actor, @Valid @RequestBody WindowBody body) {
        return maintenance.setWindow(actor, body.startsAt(), body.endsAt(), body.reason());
    }

    @DeleteMapping("/maintenance/window")
    @PreAuthorize(MANAGE)
    @Transactional
    State clearWindow(@AuthenticationPrincipal Jwt actor) {
        return maintenance.clearWindow(actor);
    }

    @PostMapping("/maintenance/integrity-check")
    @PreAuthorize(READ)
    @Transactional
    Result integrityCheck(@AuthenticationPrincipal Jwt actor) {
        return integrity.run(actor);
    }
}
