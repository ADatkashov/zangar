package com.zangar.homeservices.settings.api.shared;

import com.zangar.homeservices.settings.application.MaintenanceService;
import com.zangar.homeservices.web.ApiError;
import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import java.io.IOException;
import java.time.Duration;
import java.time.OffsetDateTime;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;
import tools.jackson.databind.ObjectMapper;

/**
 * While maintenance is in force every product API call except Control and signed PSP webhooks is answered 503 with the
 * unified error body and Retry-After. Runs after authentication, so unauthenticated callers still get 401.
 */
@Component
class MaintenanceFilter extends OncePerRequestFilter {
    private final MaintenanceService maintenance;
    private final ObjectMapper mapper;

    MaintenanceFilter(MaintenanceService maintenance, ObjectMapper mapper) {
        this.maintenance = maintenance;
        this.mapper = mapper;
    }

    static boolean exempt(String path) {
        return !path.startsWith("/api/v1/") || path.startsWith("/api/v1/control/") || path.startsWith("/api/v1/payments/webhooks/");
    }

    @Override
    protected void doFilterInternal(HttpServletRequest req, HttpServletResponse res, FilterChain chain) throws ServletException, IOException {
        if (exempt(req.getRequestURI())) {
            chain.doFilter(req, res);
            return;
        }
        MaintenanceService.Gate gate = maintenance.gate();
        if (!gate.inForce()) {
            chain.doFilter(req, res);
            return;
        }
        long retry = gate.until() == null ? 300 : Math.max(30, Math.min(3600, Duration.between(OffsetDateTime.now(), gate.until()).toSeconds()));
        res.setStatus(503);
        res.setHeader("Retry-After", String.valueOf(retry));
        res.setContentType(MediaType.APPLICATION_JSON_VALUE);
        res.setCharacterEncoding("UTF-8");
        String message = gate.message() == null ? "The service is temporarily under maintenance" : gate.message();
        mapper.writeValue(res.getOutputStream(), ApiError.of("maintenance", message));
    }
}
