package com.zangar.homeservices.system.application;

import com.zangar.homeservices.system.infrastructure.DatabasePingRepository;
import java.time.OffsetDateTime;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

/** This service's liveness, database ping and the payments configuration (read-only). */
@Service
public class SystemStatusService {
    private final DatabasePingRepository database;
    private final String paymentsProvider;
    private final int commissionBps;

    SystemStatusService(DatabasePingRepository database,
                        @Value("${zangar.payments.provider:none}") String paymentsProvider,
                        @Value("${zangar.payments.commission-bps:0}") int commissionBps) {
        this.database = database;
        this.paymentsProvider = paymentsProvider;
        this.commissionBps = commissionBps;
    }

    public SystemStatusView status() {
        String state = "UP";
        try {
            database.ping();
        } catch (RuntimeException e) {
            state = "DOWN";
        }
        return new SystemStatusView("home-services", "UP".equals(state) ? "UP" : "DEGRADED", state,
                OffsetDateTime.now().toString(), paymentsProvider, commissionBps);
    }
}
