package com.zangar.beauty.featureflags.application;

/**
 * Evaluates a platform feature flag (ADR-023). Implementations fail closed: any doubt
 * (unconfigured, unreachable, unexpected answer) means the flag is off.
 */
public interface FeatureFlagProvider {
    boolean isEnabled(String key, String bearerToken);
}
