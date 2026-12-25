package com.zangar.homeservices.system.api.control;

import java.time.OffsetDateTime;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/** Control's system status for this service only (slot 116): liveness, a live database ping, and the payments env config read-only (slot 111). */
@RestController
@RequestMapping("/api/v1")
class SystemController {
    record SystemStatusView(String service, String status, String database, String checkedAt,
                            String paymentsProvider, int commissionBps) {}

    private final JdbcClient jdbc;
    private final String paymentsProvider;
    private final int commissionBps;

    SystemController(JdbcClient jdbc,
                     @Value("${zangar.payments.provider:none}") String paymentsProvider,
                     @Value("${zangar.payments.commission-bps:0}") int commissionBps) {
        this.jdbc = jdbc;
        this.paymentsProvider = paymentsProvider;
        this.commissionBps = commissionBps;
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
                OffsetDateTime.now().toString(), paymentsProvider, commissionBps);
    }
}
