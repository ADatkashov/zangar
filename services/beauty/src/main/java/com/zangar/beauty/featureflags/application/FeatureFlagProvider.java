package com.zangar.beauty.featureflags.application;

import java.util.Optional;

/**
 * Evaluates a platform feature flag (ADR-023). Implementations fail closed: any doubt
 * (unconfigured, unreachable, unexpected answer) means the flag is off.
 */
public interface FeatureFlagProvider {
    boolean isEnabled(String key, String bearerToken);

    /** Like {@link #isEnabled}, but empty when nobody could tell: still closed, yet not reported as switched off. */
    default Optional<Boolean> state(String key, String bearerToken) {
        return Optional.of(isEnabled(key, bearerToken));
    }
}
