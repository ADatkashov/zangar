package com.zangar.homeservices.system.application;

public record SystemStatusView(String service, String status, String database, String checkedAt,
                               String paymentsProvider, int commissionBps) {}
