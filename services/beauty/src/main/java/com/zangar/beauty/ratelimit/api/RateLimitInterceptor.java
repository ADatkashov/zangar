package com.zangar.beauty.ratelimit.api;

import com.zangar.beauty.ratelimit.application.RateLimiter;
import com.zangar.beauty.web.ApiError;
import io.micrometer.core.instrument.MeterRegistry;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import java.security.Principal;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Component;
import org.springframework.web.servlet.HandlerInterceptor;
import tools.jackson.databind.ObjectMapper;

/** Limits anonymous reads per client address and booking writes per account. */
@Component
public class RateLimitInterceptor implements HandlerInterceptor {
    private final RateLimiter limiter;
    private final MeterRegistry meters;
    private final ObjectMapper mapper;
    private final int publicReads;
    private final int bookingWrites;
    private final int proxyHops;

    RateLimitInterceptor(RateLimiter limiter, MeterRegistry meters, ObjectMapper mapper,
                         @Value("${zangar.rate-limit.public-reads-per-minute:120}") int publicReads,
                         @Value("${zangar.rate-limit.booking-writes-per-minute:20}") int bookingWrites,
                         @Value("${zangar.rate-limit.trusted-proxy-hops:1}") int proxyHops) {
        this.limiter = limiter;
        this.meters = meters;
        this.mapper = mapper;
        this.publicReads = publicReads;
        this.bookingWrites = bookingWrites;
        this.proxyHops = proxyHops;
    }

    @Override
    public boolean preHandle(HttpServletRequest request, HttpServletResponse response, Object handler) throws Exception {
        String path = request.getRequestURI().substring(request.getContextPath().length());
        boolean read = "GET".equals(request.getMethod());
        String bucket;
        long wait;
        Principal caller = request.getUserPrincipal();
        if (read && path.startsWith("/api/v1/public/")) {
            bucket = "public_read";
            wait = publicReads > 0 ? limiter.retryAfterSeconds(bucket + ':' + clientAddress(request), publicReads) : 0;
        } else if (!read && caller != null && isBookingWrite(path)) {
            bucket = "booking_write";
            wait = bookingWrites > 0 ? limiter.retryAfterSeconds(bucket + ':' + caller.getName(), bookingWrites) : 0;
        } else {
            return true;
        }
        if (wait == 0) return true;
        meters.counter("zangar.beauty.rate_limited", "bucket", bucket).increment();
        response.setStatus(429);
        response.setHeader(HttpHeaders.RETRY_AFTER, Long.toString(wait));
        response.setContentType(MediaType.APPLICATION_JSON_VALUE);
        mapper.writeValue(response.getOutputStream(), ApiError.of("rate_limited", "Too many requests; try again later"));
        return false;
    }

    private static boolean isBookingWrite(String path) {
        return path.startsWith("/api/v1/consumer/appointments") || path.startsWith("/api/v1/pro/invite/");
    }

    /**
     * The address the outermost trusted proxy saw. Entries further left in X-Forwarded-For are sent by the
     * caller and must not be trusted.
     */
    String clientAddress(HttpServletRequest request) {
        String forwarded = request.getHeader("X-Forwarded-For");
        if (proxyHops > 0 && forwarded != null) {
            String[] hops = forwarded.split(",");
            return hops[Math.max(0, hops.length - proxyHops)].strip();
        }
        return request.getRemoteAddr();
    }
}
