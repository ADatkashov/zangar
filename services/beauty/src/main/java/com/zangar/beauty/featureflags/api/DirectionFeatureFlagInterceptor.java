package com.zangar.beauty.featureflags.api;

import com.zangar.beauty.featureflags.application.BeautyFlags;
import com.zangar.beauty.featureflags.application.DirectionGate;
import com.zangar.beauty.featureflags.application.FeatureFlagProvider;
import com.zangar.beauty.web.ApiError;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Component;
import org.springframework.web.servlet.HandlerInterceptor;
import org.springframework.web.servlet.HandlerMapping;
import tools.jackson.databind.ObjectMapper;

/** Fail-closed switch of the whole Beauty direction; see {@link DirectionGate} for what it covers. */
@Component
public class DirectionFeatureFlagInterceptor implements HandlerInterceptor {
    private final FeatureFlagProvider flags;
    private final ObjectMapper mapper;

    public DirectionFeatureFlagInterceptor(FeatureFlagProvider flags, ObjectMapper mapper) {
        this.flags = flags;
        this.mapper = mapper;
    }

    @Override
    public boolean preHandle(HttpServletRequest request, HttpServletResponse response, Object handler) throws Exception {
        String pattern = (String) request.getAttribute(HandlerMapping.BEST_MATCHING_PATTERN_ATTRIBUTE);
        if (!DirectionGate.requiresDirection(request.getMethod(), pattern)
                || flags.isEnabled(BeautyFlags.DIRECTION, request.getHeader("Authorization"))) {
            return true;
        }
        response.setStatus(HttpServletResponse.SC_FORBIDDEN);
        response.setContentType(MediaType.APPLICATION_JSON_VALUE);
        mapper.writeValue(response.getOutputStream(), ApiError.of("feature_disabled", "Beauty is disabled"));
        return false;
    }
}
