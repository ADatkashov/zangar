package com.zangar.beauty.notifications.api.shared;

import com.zangar.beauty.notifications.application.DeviceService;
import com.zangar.beauty.notifications.domain.Device;
import com.zangar.beauty.notifications.domain.Preferences;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.Authentication;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1/notifications")
public class DeviceController {
    private final DeviceService devices;

    public DeviceController(DeviceService devices) {
        this.devices = devices;
    }

    @PreAuthorize("hasAnyAuthority('ROLE_consumer', 'ROLE_business', 'ROLE_pro')")
    @PutMapping("/devices")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Transactional
    void register(Authentication auth, @RequestBody Device d) {
        devices.register(auth, d);
    }

    @PreAuthorize("hasAnyAuthority('ROLE_consumer', 'ROLE_business', 'ROLE_pro')")
    @DeleteMapping("/devices")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    void revoke(Authentication auth, @RequestParam String app, @RequestParam UUID installationId) {
        devices.revoke(auth, app, installationId);
    }

    @PreAuthorize("hasAnyAuthority('ROLE_consumer', 'ROLE_business', 'ROLE_pro')")
    @GetMapping("/preferences")
    Preferences preferences(Authentication auth, @RequestParam String app) {
        return devices.preferences(auth, app);
    }

    @PreAuthorize("hasAnyAuthority('ROLE_consumer', 'ROLE_business', 'ROLE_pro')")
    @PutMapping("/preferences")
    Preferences update(Authentication auth, @RequestParam String app, @RequestBody Preferences p) {
        return devices.updatePreferences(auth, app, p);
    }
}
