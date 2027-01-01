package com.zangar.beauty.clients.api.client;

import com.zangar.beauty.clients.application.ClientBlockService;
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
 * A blocked client cannot start anything new: a booking, a new time for one, a review. Cancelling, history, the answer
 * to a final price and payment of existing appointments keep working, as do the salon's own entries.
 */
@Configuration
class ClientBlockInterceptor implements WebMvcConfigurer {
    static final String[] NEW_ACTIONS = {"/api/v1/consumer/appointments",
            "/api/v1/consumer/appointments/*/reschedule", "/api/v1/consumer/appointments/*/review"};

    private final ClientBlockService blocks;

    ClientBlockInterceptor(ClientBlockService blocks) {
        this.blocks = blocks;
    }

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
        }).addPathPatterns(NEW_ACTIONS);
    }
}
