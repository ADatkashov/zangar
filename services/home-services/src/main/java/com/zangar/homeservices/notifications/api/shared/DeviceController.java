package com.zangar.homeservices.notifications.api.shared;

import com.zangar.homeservices.notifications.application.DeviceModels.Device;
import com.zangar.homeservices.notifications.application.DeviceModels.Preferences;
import com.zangar.homeservices.notifications.application.DeviceService;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.Authentication;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

/** Push registration and preferences: one URL for all four applications, told apart by the {@code app} value. */
@RestController
@RequestMapping("/api/v1/notifications")
class DeviceController {
    private final DeviceService devices;
    DeviceController(DeviceService devices) { this.devices = devices; }

    @PreAuthorize("hasAnyAuthority('ROLE_consumer', 'ROLE_business', 'ROLE_pro', 'ROLE_control')")
    @PutMapping("/devices")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Transactional
    void register(Authentication auth, @RequestBody Device d) {
        devices.register(auth, d);
    }

    @PreAuthorize("hasAnyAuthority('ROLE_consumer', 'ROLE_business', 'ROLE_pro', 'ROLE_control')")
    @DeleteMapping("/devices")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    void revoke(Authentication auth, @RequestParam String app, @RequestParam UUID installationId) {
        devices.revoke(auth, app, installationId);
    }

    @PreAuthorize("hasAnyAuthority('ROLE_consumer', 'ROLE_business', 'ROLE_pro', 'ROLE_control')")
    @GetMapping("/preferences")
    Preferences preferences(Authentication auth, @RequestParam String app) {
        return devices.preferences(auth, app);
    }

    /** Partial update: only the fields that are present change; the stored settings are returned. */
    @PreAuthorize("hasAnyAuthority('ROLE_consumer', 'ROLE_business', 'ROLE_pro', 'ROLE_control')")
    @PutMapping("/preferences")
    Preferences update(Authentication auth, @RequestParam String app, @RequestBody Preferences p) {
        return devices.update(auth, app, p);
    }
}
