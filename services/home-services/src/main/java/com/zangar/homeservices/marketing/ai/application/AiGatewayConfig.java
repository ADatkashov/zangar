package com.zangar.homeservices.marketing.ai.application;

import com.zangar.homeservices.marketing.ai.infrastructure.MockAiProvider;
import java.time.Clock;
import java.time.Duration;
import java.util.List;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

/** The one gateway of the service, shared by the campaign assistant and the AI Tower so they share limits and the breaker. */
@Configuration
class AiGatewayConfig {
    @Bean
    AiGateway aiGateway() {
        // Only the offline mock provider exists until the owner supplies provider credentials (docs/marketing/MARKETING_PROVIDER_SETUP.md).
        return new AiGateway(List.of(new MockAiProvider()), 12_000, 2, Duration.ofMillis(200), 5, Duration.ofSeconds(60),
                Clock.systemUTC(), d -> Thread.sleep(d.toMillis()));
    }
}
