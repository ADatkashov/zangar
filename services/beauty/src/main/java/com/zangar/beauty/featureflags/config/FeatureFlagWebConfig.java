package com.zangar.beauty.featureflags.config;

import org.springframework.context.annotation.Configuration;
import org.springframework.web.servlet.config.annotation.InterceptorRegistry;
import org.springframework.web.servlet.config.annotation.WebMvcConfigurer;
import com.zangar.beauty.featureflags.api.PartnerFeatureFlagInterceptor;

/** Applies the cabinet flag gate to every partner API route (after the security filter chain). */
@Configuration
public class FeatureFlagWebConfig implements WebMvcConfigurer {
    private final PartnerFeatureFlagInterceptor interceptor;

    public FeatureFlagWebConfig(PartnerFeatureFlagInterceptor interceptor) {
        this.interceptor = interceptor;
    }

    @Override
    public void addInterceptors(InterceptorRegistry registry) {
        registry.addInterceptor(interceptor).addPathPatterns("/api/v1/partner/**");
    }
}
