package com.zangar.homeservices.system;

import java.time.OffsetDateTime;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/** Control's system status for this service only (slot 116): liveness plus a live database ping. */
@RestController
@RequestMapping("/api/v1")
class SystemController {
    record SystemStatusView(String service, String status, String database, String checkedAt) {}

    private final JdbcClient jdbc;

    SystemController(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    @GetMapping("/control/system/status")
    @PreAuthorize("hasAuthority('ROLE_control')")
    SystemStatusView status() {
        String database = "UP";
        try {
            jdbc.sql("SELECT 1").query(Integer.class).single();
        } catch (RuntimeException e) {
            database = "DOWN";
        }
        return new SystemStatusView("home-services", "UP".equals(database) ? "UP" : "DEGRADED", database,
                OffsetDateTime.now().toString());
    }
}
