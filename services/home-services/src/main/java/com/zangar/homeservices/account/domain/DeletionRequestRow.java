package com.zangar.homeservices.account.domain;

/** One account deletion request as operators see it; no name or phone is held. */
public record DeletionRequestRow(String subject, String status, String requestedAt, String scheduledFor,
                                 String lastAttemptAt, String cancelledAt, String completedAt) {}
