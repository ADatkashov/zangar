package com.zangar.beauty.featureflags.api;

import com.zangar.beauty.featureflags.application.BeautyFlags;
import com.zangar.beauty.featureflags.application.DirectionGate;
import com.zangar.beauty.featureflags.application.FeatureFlagProvider;
import com.zangar.beauty.web.ApiError;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import java.io.IOException;
import java.util.Optional;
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
        if (!DirectionGate.requiresDirection(request.getMethod(), pattern)) {
            return true;
        }
        Optional<Boolean> on = flags.state(BeautyFlags.DIRECTION, request.getHeader("Authorization"));
        if (on.orElse(false)) {
            return true;
        }
        if (on.isPresent()) {
            write(response, HttpServletResponse.SC_FORBIDDEN, ApiError.of("feature_disabled", "Beauty is disabled"));
        } else {
            response.setHeader("Retry-After", "30");
            write(response, HttpServletResponse.SC_SERVICE_UNAVAILABLE,
                    ApiError.of("direction_unavailable", "Beauty is temporarily unavailable"));
        }
        return false;
    }

    private void write(HttpServletResponse response, int status, ApiError error) throws IOException {
        response.setStatus(status);
        response.setContentType(MediaType.APPLICATION_JSON_VALUE);
        mapper.writeValue(response.getOutputStream(), error);
    }
}
