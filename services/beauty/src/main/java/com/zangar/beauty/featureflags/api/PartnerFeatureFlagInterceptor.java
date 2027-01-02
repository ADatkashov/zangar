package com.zangar.beauty.featureflags.api;

import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Component;
import org.springframework.web.servlet.HandlerInterceptor;

import java.util.Optional;
import tools.jackson.databind.ObjectMapper;
import com.zangar.beauty.featureflags.application.BeautyFlags;
import com.zangar.beauty.featureflags.application.FeatureFlagProvider;
import com.zangar.beauty.web.ApiError;

/**
 * Fail-closed gate for the partner cabinet: off means 403 feature_disabled before any handler runs, and no answer
 * from the flag service means 503 direction_unavailable, so a sleeping service is not reported as a switch-off.
 */
@Component
public class PartnerFeatureFlagInterceptor implements HandlerInterceptor {
    private final FeatureFlagProvider flags;
    private final ObjectMapper mapper;

    public PartnerFeatureFlagInterceptor(FeatureFlagProvider flags, ObjectMapper mapper) {
        this.flags = flags;
        this.mapper = mapper;
    }

    @Override
    public boolean preHandle(HttpServletRequest request, HttpServletResponse response, Object handler)
            throws Exception {
        Optional<Boolean> on = flags.state(BeautyFlags.PARTNER_CABINET, request.getHeader("Authorization"));
        if (on.orElse(false)) {
            return true;
        }
        if (on.isPresent()) {
            response.setStatus(HttpServletResponse.SC_FORBIDDEN);
        } else {
            response.setStatus(HttpServletResponse.SC_SERVICE_UNAVAILABLE);
            response.setHeader("Retry-After", "30");
        }
        response.setContentType(MediaType.APPLICATION_JSON_VALUE);
        mapper.writeValue(response.getOutputStream(), on.isPresent()
                ? ApiError.of("feature_disabled", "Beauty partner cabinet is disabled")
                : ApiError.of("direction_unavailable", "Beauty is temporarily unavailable"));
        return false;
    }
}
