package com.zangar.homeservices.shared;

import com.zangar.dbrouting.RoutingException;
import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import java.io.IOException;
import java.util.Map;
import java.util.UUID;
import org.springframework.boot.web.servlet.FilterRegistrationBean;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.core.Ordered;
import org.springframework.web.filter.OncePerRequestFilter;
import org.springframework.web.method.HandlerMethod;
import org.springframework.web.servlet.HandlerInterceptor;
import org.springframework.web.servlet.HandlerMapping;
import org.springframework.web.servlet.config.annotation.InterceptorRegistry;
import org.springframework.web.servlet.config.annotation.WebMvcConfigurer;

/**
 * Binds the shard of a request before its handler, and so before any transaction, runs: the primary for everything
 * that happens ahead of the handler (authorities, client blocks, maintenance), then what {@link ShardRules} says.
 */
@Configuration(proxyBeanMethods = false)
public class ShardInterceptor implements WebMvcConfigurer, HandlerInterceptor {
    private static final String OWN_PACKAGE = "com.zangar.homeservices";
    private static final String DEFAULT_CITY = "almaty";

    private final Shards shards;
    private final ShardEntities entities;
    private final ShardRules rules = ShardRules.load();

    ShardInterceptor(Shards shards, ShardEntities entities) {
        this.shards = shards;
        this.entities = entities;
    }

    @Bean
    FilterRegistrationBean<OncePerRequestFilter> shardPrimaryFilter() {
        var registration = new FilterRegistrationBean<OncePerRequestFilter>(new OncePerRequestFilter() {
            @Override
            protected void doFilterInternal(HttpServletRequest request, HttpServletResponse response,
                                            FilterChain chain) throws ServletException, IOException {
                if (!shards.several()) {
                    chain.doFilter(request, response);
                    return;
                }
                try (var primary = shards.router().bind(shards.primary())) {
                    chain.doFilter(request, response);
                } finally {
                    ShardBinding.release(request);
                }
            }
        });
        // After the correlation id, before security: its authority lookups read the database.
        registration.setOrder(Ordered.HIGHEST_PRECEDENCE + 10);
        return registration;
    }

    @Override
    public void addInterceptors(InterceptorRegistry registry) {
        registry.addInterceptor(this);
    }

    @Override
    public boolean preHandle(HttpServletRequest request, HttpServletResponse response, Object handler) {
        if (!(handler instanceof HandlerMethod method) || !shards.several()
                || !method.getBeanType().getName().startsWith(OWN_PACKAGE)) {
            return true;
        }
        String pattern = String.valueOf(request.getAttribute(HandlerMapping.BEST_MATCHING_PATTERN_ATTRIBUTE));
        String verb = "HEAD".equals(request.getMethod()) ? "GET" : request.getMethod();
        ShardRules.Rule rule = rules.of(verb, pattern).orElseThrow(
                () -> new RoutingException.Unroutable("endpoint has no shard rule: " + verb + " " + pattern));
        request.setAttribute(ShardBinding.RULE, rule);
        String code = switch (rule.kind()) {
            case CITY -> shards.shardOfCity(city(request));
            case COMPANY -> entities.companyShard();
            case PRO -> entities.specialistShard();
            case ID -> identifier(pathVariable(request, rule.name()), rule.entity());
            case PARAM -> identifier(request.getParameter(rule.name()), rule.entity());
            case REFUSE -> throw new RoutingException.NotAvailable("not available across shards: " + pattern);
            case PRIMARY, BODY, BODYCITY, FAN, EACH -> null;
        };
        if (code != null) {
            ShardBinding.bind(request, shards, code);
        }
        return true;
    }

    @Override
    public void afterCompletion(HttpServletRequest request, HttpServletResponse response, Object handler,
                                Exception failure) {
        ShardBinding.release(request);
    }

    private static String city(HttpServletRequest request) {
        String city = request.getParameter("city");
        return city == null || city.isBlank() ? DEFAULT_CITY : city;
    }

    private static String pathVariable(HttpServletRequest request, String name) {
        return request.getAttribute(HandlerMapping.URI_TEMPLATE_VARIABLES_ATTRIBUTE) instanceof Map<?, ?> map
                && map.get(name) instanceof String value ? value : null;
    }

    /** A missing or malformed identifier is left to argument binding; the primary answers it. */
    private String identifier(String value, String entity) {
        if (value == null) {
            return null;
        }
        try {
            return entities.shardOf(entity, UUID.fromString(value)).orElse(null);
        } catch (IllegalArgumentException e) {
            return null;
        }
    }
}
