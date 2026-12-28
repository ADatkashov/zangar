package com.zangar.featureflags.flags.domain;

/** Operator view of a stored flag row (control list and toggle responses). */
public record FlagView(String key, boolean enabled, String updatedAt, String updatedBy) {}
