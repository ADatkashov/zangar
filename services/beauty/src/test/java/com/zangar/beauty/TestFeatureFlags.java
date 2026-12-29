package com.zangar.beauty;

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

    @Bean
    @Primary
    FeatureFlagProvider testFeatureFlags() {
        return (key, bearerToken) -> ENABLED.get() && !DISABLED.contains(key);
    }
}
