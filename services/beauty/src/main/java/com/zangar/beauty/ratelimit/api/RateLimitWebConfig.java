package com.zangar.beauty.ratelimit.api;

import org.springframework.context.annotation.Configuration;
import org.springframework.core.Ordered;
import org.springframework.web.servlet.config.annotation.InterceptorRegistry;
import org.springframework.web.servlet.config.annotation.WebMvcConfigurer;

/** Runs before the feature gates, so that a flood never reaches the flag service. */
@Configuration
public class RateLimitWebConfig implements WebMvcConfigurer {
    private final RateLimitInterceptor interceptor;

    RateLimitWebConfig(RateLimitInterceptor interceptor) {
        this.interceptor = interceptor;
    }

    @Override
    public void addInterceptors(InterceptorRegistry registry) {
        registry.addInterceptor(interceptor).addPathPatterns("/api/v1/**").order(Ordered.HIGHEST_PRECEDENCE);
    }
}
