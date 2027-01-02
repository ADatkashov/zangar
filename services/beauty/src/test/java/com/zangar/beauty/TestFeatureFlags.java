package com.zangar.beauty;

import java.util.Optional;
import java.util.Set;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.atomic.AtomicBoolean;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Primary;
import com.zangar.beauty.featureflags.application.FeatureFlagProvider;

/**
 * Test stub for the platform flags (ADR-023): enabled by default so existing partner flows keep
 * working; gate tests flip {@link #ENABLED} and must reset it afterwards.
 */
@TestConfiguration
public class TestFeatureFlags {
    static final AtomicBoolean ENABLED = new AtomicBoolean(true);
    /** Keys switched off on their own. */
    static final Set<String> DISABLED = ConcurrentHashMap.newKeySet();

    /** Keys the flag service gives no answer for. */
    static final Set<String> UNKNOWN = ConcurrentHashMap.newKeySet();

    @Bean
    @Primary
    FeatureFlagProvider testFeatureFlags() {
        return new FeatureFlagProvider() {
            @Override
            public boolean isEnabled(String key, String bearerToken) {
                return state(key, bearerToken).orElse(false);
            }

            @Override
            public Optional<Boolean> state(String key, String bearerToken) {
                return UNKNOWN.contains(key)
                        ? Optional.empty()
                        : Optional.of(ENABLED.get() && !DISABLED.contains(key));
            }
        };
    }
}
