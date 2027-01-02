package com.zangar.aitower.config;

import java.time.Duration;
import org.springframework.boot.context.properties.ConfigurationProperties;

@ConfigurationProperties("zangar.ai-tower")
public record TowerProperties(String ownerToken, Duration lease, Duration runnerStaleAfter, Duration observationStaleAfter,
                              int maxAttempts, Duration retryBackoff, int maxParallelRuns, int dailyRunLimit) {}
