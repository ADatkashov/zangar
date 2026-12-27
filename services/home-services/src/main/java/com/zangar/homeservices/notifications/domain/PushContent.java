package com.zangar.homeservices.notifications.domain;

/**
 * What the device shows. {@code category} picks the Android channel (see {@link PushTemplates.Category}); {@code high} requests
 * high delivery priority (time-sensitive events). Contains no tokens and is never persisted.
 */
public record PushContent(String title, String body, String category, boolean high) {}
