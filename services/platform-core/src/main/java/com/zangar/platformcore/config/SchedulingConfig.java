package com.zangar.platformcore.config;

import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Configuration;
import org.springframework.scheduling.annotation.EnableScheduling;

/**
 * The only switch for background jobs. The one-shot migration job turns it off: a scheduler thread would keep its JVM
 * alive after Flyway has finished, and the job would never end.
 */
@Configuration(proxyBeanMethods = false)
@EnableScheduling
@ConditionalOnProperty(name = "zangar.scheduling.enabled", havingValue = "true", matchIfMissing = true)
class SchedulingConfig {
}
