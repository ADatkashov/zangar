package com.zangar.homeservices.featureflags.api;

import com.zangar.homeservices.featureflags.application.DirectionGate;
import com.zangar.homeservices.featureflags.application.DirectionSwitch;
import com.zangar.homeservices.web.ApiError;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.MediaType;
import org.springframework.web.servlet.HandlerInterceptor;
import org.springframework.web.servlet.HandlerMapping;
import org.springframework.web.servlet.config.annotation.InterceptorRegistry;
import org.springframework.web.servlet.config.annotation.WebMvcConfigurer;
import tools.jackson.databind.ObjectMapper;

/** Direction switch, applied after the security filter chain; see {@link DirectionGate} for what it covers. */
@Configuration
class DirectionInterceptor implements WebMvcConfigurer, HandlerInterceptor {
    private final DirectionSwitch direction;
    private final ObjectMapper mapper;

    DirectionInterceptor(DirectionSwitch direction, ObjectMapper mapper) {
        this.direction = direction;
        this.mapper = mapper;
    }

    @Override
    public void addInterceptors(InterceptorRegistry registry) {
        registry.addInterceptor(this).addPathPatterns("/api/v1/**");
    }

    @Override
    public boolean preHandle(HttpServletRequest request, HttpServletResponse response, Object handler) throws Exception {
        String pattern = (String) request.getAttribute(HandlerMapping.BEST_MATCHING_PATTERN_ATTRIBUTE);
        if (!DirectionGate.requiresDirection(request.getMethod(), pattern) || direction.isOpen()) return true;
        response.setStatus(HttpServletResponse.SC_FORBIDDEN);
        response.setContentType(MediaType.APPLICATION_JSON_VALUE);
        mapper.writeValue(response.getOutputStream(), ApiError.of("feature_disabled", "Home Services is disabled"));
        return false;
    }
}
