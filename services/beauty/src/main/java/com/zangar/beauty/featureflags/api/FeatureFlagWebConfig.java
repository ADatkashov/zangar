package com.zangar.beauty.featureflags.api;

import org.springframework.context.annotation.Configuration;
import org.springframework.web.servlet.config.annotation.InterceptorRegistry;
import org.springframework.web.servlet.config.annotation.WebMvcConfigurer;
import com.zangar.beauty.featureflags.api.PartnerFeatureFlagInterceptor;

/** Applies the cabinet and direction flag gates to the API routes (after the security filter chain). */
@Configuration
public class FeatureFlagWebConfig implements WebMvcConfigurer {
    private final PartnerFeatureFlagInterceptor interceptor;

    private final DirectionFeatureFlagInterceptor direction;

    public FeatureFlagWebConfig(PartnerFeatureFlagInterceptor interceptor, DirectionFeatureFlagInterceptor direction) {
        this.direction = direction;
        this.interceptor = interceptor;
    }

    @Override
    public void addInterceptors(InterceptorRegistry registry) {
        registry.addInterceptor(interceptor).addPathPatterns("/api/v1/partner/**");
        registry.addInterceptor(direction).addPathPatterns("/api/v1/**");
    }
}
