package com.zangar.aitower.security;

import com.zangar.aitower.config.TowerProperties;
import jakarta.servlet.DispatcherType;
import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import java.io.IOException;
import java.util.List;
import org.springframework.boot.autoconfigure.condition.ConditionalOnWebApplication;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.security.web.authentication.UsernamePasswordAuthenticationFilter;
import org.springframework.web.filter.OncePerRequestFilter;

/** Deny by default, stateless, bearer tokens. Owner and runner are separate roles with separate URL spaces. */
@Configuration
@ConditionalOnWebApplication
public class SecurityConfig {
    static final int MIN_OWNER_TOKEN = 32;

    @Bean
    SecurityFilterChain chain(HttpSecurity http, TowerProperties properties, RunnerTokens runners) throws Exception {
        String owner = properties.ownerToken();
        if (owner == null || owner.length() < MIN_OWNER_TOKEN) {
            throw new IllegalStateException("AI_TOWER_OWNER_TOKEN must have at least " + MIN_OWNER_TOKEN + " characters");
        }
        String ownerHash = Tokens.hash(owner);
        http.csrf(c -> c.disable())
            .sessionManagement(s -> s.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
            .addFilterBefore(new BearerFilter(ownerHash, runners), UsernamePasswordAuthenticationFilter.class)
            .headers(h -> h.contentSecurityPolicy(p -> p.policyDirectives("default-src 'self'; frame-ancestors 'none'")))
            .authorizeHttpRequests(a -> a
                    // Without this an unhandled error would be reported as 401, which a runtime takes as a refusal.
                    .dispatcherTypeMatchers(DispatcherType.ERROR).permitAll()
                    .requestMatchers("/", "/index.html", "/app.js", "/app.css", "/actuator/health", "/actuator/health/**").permitAll()
                    .requestMatchers("/api/v1/control/**").hasRole("OWNER")
                    .requestMatchers("/api/v1/runner/**").hasRole("RUNNER")
                    .anyRequest().denyAll())
            .exceptionHandling(e -> e
                    .authenticationEntryPoint((req, res, ex) -> write(res, 401, "unauthorized"))
                    .accessDeniedHandler((req, res, ex) -> write(res, 403, "forbidden")));
        return http.build();
    }

    private static void write(HttpServletResponse response, int status, String code) throws IOException {
        response.setStatus(status);
        response.setContentType("application/json");
        response.getWriter().write("{\"code\":\"" + code + "\"}");
    }

    private static final class BearerFilter extends OncePerRequestFilter {
        private final String ownerHash;
        private final RunnerTokens runners;

        BearerFilter(String ownerHash, RunnerTokens runners) {
            this.ownerHash = ownerHash;
            this.runners = runners;
        }

        @Override
        protected void doFilterInternal(HttpServletRequest request, HttpServletResponse response, FilterChain chain)
                throws ServletException, IOException {
            String header = request.getHeader("Authorization");
            if (header != null && header.startsWith("Bearer ")) {
                String hash = Tokens.hash(header.substring(7));
                Caller caller = hash.equals(ownerHash) ? Caller.ownerCaller() : runners.byTokenHash(hash).orElse(null);
                if (caller != null) {
                    var role = new SimpleGrantedAuthority(caller.owner() ? "ROLE_OWNER" : "ROLE_RUNNER");
                    SecurityContextHolder.getContext()
                            .setAuthentication(new UsernamePasswordAuthenticationToken(caller, null, List.of(role)));
                }
            }
            chain.doFilter(request, response);
        }
    }
}
