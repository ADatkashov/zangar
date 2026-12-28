package com.zangar.featureflags.flags.application;

import jakarta.validation.constraints.NotNull;

/** Control toggle body. */
public record FlagWrite(@NotNull Boolean enabled) {}
