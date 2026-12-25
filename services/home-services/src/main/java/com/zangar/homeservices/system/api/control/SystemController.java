package com.zangar.homeservices.system.api.control;

import com.zangar.homeservices.system.application.SystemStatusService;
import com.zangar.homeservices.system.application.SystemStatusView;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/** Control's system status for this service only (slot 116): liveness, a live database ping, and the payments env config read-only (slot 111). */
@RestController
@RequestMapping("/api/v1")
class SystemController {
    private final SystemStatusService system;

    SystemController(SystemStatusService system) {
        this.system = system;
    }

    @GetMapping("/control/system/status")
    @PreAuthorize("hasAuthority('ROLE_control')")
    SystemStatusView status() {
        return system.status();
    }
}
