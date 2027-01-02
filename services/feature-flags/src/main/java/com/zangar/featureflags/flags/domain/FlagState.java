package com.zangar.featureflags.flags.domain;

/** Evaluation result for one key. An unknown key evaluates to disabled (fail closed). */
public record FlagState(String key, boolean enabled) {}
