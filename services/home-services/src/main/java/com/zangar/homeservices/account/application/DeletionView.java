package com.zangar.homeservices.account.application;

import com.fasterxml.jackson.annotation.JsonInclude;

/** The state of the caller's deletion request. */
@JsonInclude(JsonInclude.Include.NON_NULL)
public record DeletionView(String status, String requestedAt, String scheduledFor) {}
