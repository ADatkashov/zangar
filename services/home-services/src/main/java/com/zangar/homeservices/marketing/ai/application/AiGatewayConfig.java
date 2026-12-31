package com.zangar.homeservices.marketing.ai.application;

import com.zangar.homeservices.marketing.ai.domain.AiProvider;
import java.time.Clock;
import java.time.Duration;
import java.util.List;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

/** The one gateway of the service, shared by the campaign assistant and the AI Tower so they share limits and the breaker. */
@Configuration
class AiGatewayConfig {
    @Bean
    AiGateway aiGateway(AiProvider marketingAiProvider) {
        // The offline mock unless a live provider is configured (docs/marketing/INTEGRATION_AI.md).
        return new AiGateway(List.of(marketingAiProvider), 12_000, 2, Duration.ofMillis(200), 5, Duration.ofSeconds(60),
                Clock.systemUTC(), d -> Thread.sleep(d.toMillis()));
    }
}
