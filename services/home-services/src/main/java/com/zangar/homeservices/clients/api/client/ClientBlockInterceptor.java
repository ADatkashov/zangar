package com.zangar.homeservices.clients.api.client;

import com.zangar.homeservices.clients.application.ClientBlocks;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.context.annotation.Configuration;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.servlet.HandlerInterceptor;
import org.springframework.web.servlet.config.annotation.InterceptorRegistry;
import org.springframework.web.servlet.config.annotation.WebMvcConfigurer;

/**
 * ADR-017: a blocked client cannot place new orders. Enforced at the single order-creation endpoint, after authentication,
 * so the order domain code stays untouched. Other consumer features keep working.
 */
@Configuration
class ClientBlockInterceptor implements WebMvcConfigurer {
    static final String ORDER_CREATION = "/api/v1/booking-requests";

    private final ClientBlocks blocks;

    ClientBlockInterceptor(ClientBlocks blocks) { this.blocks = blocks; }

    @Override
    public void addInterceptors(InterceptorRegistry registry) {
        registry.addInterceptor(new HandlerInterceptor() {
            @Override
            public boolean preHandle(HttpServletRequest req, HttpServletResponse res, Object handler) {
                Authentication auth = SecurityContextHolder.getContext().getAuthentication();
                if ("POST".equals(req.getMethod()) && auth != null && auth.getPrincipal() instanceof Jwt jwt
                        && auth.getAuthorities().stream().anyMatch(a -> "ROLE_consumer".equals(a.getAuthority()))) {
                    blocks.requireNotBlocked(jwt.getSubject());
                }
                return true;
            }
        }).addPathPatterns(ORDER_CREATION);
    }
}
