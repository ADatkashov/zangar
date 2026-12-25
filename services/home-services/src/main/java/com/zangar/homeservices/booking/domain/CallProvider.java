package com.zangar.homeservices.booking.domain;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.core.env.Environment;

/**
 * B2 call-through seam: connects a partner with the booking's customer without exposing either
 * phone number. The production implementation will dial through a telephony provider (the
 * numbers stay inside Identity/the provider) and register here behind the same interface;
 * until then only the DEV/TEST mock exists.
 */
public interface CallProvider {
    /** Honesty label returned to clients: "mock" means no real call was placed. */
    String mode();
}

/** DEV/TEST stand-in: records the request, places no call, and says so in every response. */
class MockCallProvider implements CallProvider {
    @Override public String mode() { return "mock"; }
}

@Configuration
class CallProviderConfig {
    @Bean
    CallProvider callProvider(Environment env, @Value("${zangar.calls.provider:mock}") String provider) {
        if (!"mock".equals(provider)) {
            // No other provider is implemented yet; fail fast instead of silently not calling.
            throw new IllegalStateException("Unknown call provider '" + provider + "' (only 'mock' exists)");
        }
        if (env.matchesProfiles("prod")) {
            throw new IllegalStateException("Mock call provider must never run in prod");
        }
        return new MockCallProvider();
    }
}
