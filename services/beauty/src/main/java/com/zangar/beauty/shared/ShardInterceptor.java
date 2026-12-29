package com.zangar.beauty.shared;

import com.zangar.beauty.catalog.domain.Cities;
import com.zangar.dbrouting.domain.DomainRouting;
import com.zangar.dbrouting.registry.CityIds;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.context.annotation.Configuration;
import org.springframework.core.annotation.AnnotatedElementUtils;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.web.method.HandlerMethod;
import org.springframework.web.servlet.HandlerInterceptor;
import org.springframework.web.servlet.HandlerMapping;
import org.springframework.web.servlet.config.annotation.InterceptorRegistry;
import org.springframework.web.servlet.config.annotation.WebMvcConfigurer;

/** Binds the shard of a request before its handler runs, as its {@link Routed} annotation says. */
@Configuration(proxyBeanMethods = false)
public class ShardInterceptor implements WebMvcConfigurer, HandlerInterceptor {
    private static final String BINDING = ShardInterceptor.class.getName() + ".binding";

    private final Shards shards;
    private final ObjectProvider<DomainRouting> routing;

    ShardInterceptor(Shards shards, ObjectProvider<DomainRouting> routing) {
        this.shards = shards;
        this.routing = routing;
    }

    @Override
    public void addInterceptors(InterceptorRegistry registry) {
        registry.addInterceptor(this);
    }

    @Override
    public boolean preHandle(HttpServletRequest request, HttpServletResponse response, Object handler) {
        if (handler instanceof HandlerMethod method && shards.several()) {
            shardOf(request, method).ifPresent(code -> request.setAttribute(BINDING, routing.getObject().bind(code)));
        }
        return true;
    }

    @Override
    public void afterCompletion(HttpServletRequest request, HttpServletResponse response, Object handler,
                                Exception failure) {
        if (request.getAttribute(BINDING) instanceof DomainRouting.Binding binding) {
            request.removeAttribute(BINDING);
            binding.close();
        }
    }

    private Optional<String> shardOf(HttpServletRequest request, HandlerMethod method) {
        Routed routed = AnnotatedElementUtils.findMergedAnnotation(method.getMethod(), Routed.class);
        if (routed == null) {
            routed = AnnotatedElementUtils.findMergedAnnotation(method.getBeanType(), Routed.class);
        }
        if (routed == null || routed.value() == Routed.By.IN_HANDLER) {
            return Optional.empty();
        }
        Routed.By by = routed.value();
        String id = routed.id();
        return Optional.of(switch (by) {
            case PRIMARY -> shards.primary();
            case CITY -> routing.getObject().shardOfCity(CityIds.of(Cities.orDefault(request.getParameter("city"))));
            case MEMBER, SPECIALIST -> shards.find(by.cityQuery(),
                    SecurityContextHolder.getContext().getAuthentication().getName()).orElse(shards.primary());
            default -> identifier(request, id)
                    .flatMap(value -> shards.find(by.cityQuery(), value)).orElse(shards.primary());
        });
    }

    /** A malformed identifier is left to argument binding, which rejects it. */
    private static Optional<UUID> identifier(HttpServletRequest request, String name) {
        Object variables = request.getAttribute(HandlerMapping.URI_TEMPLATE_VARIABLES_ATTRIBUTE);
        if (variables instanceof Map<?, ?> map && map.get(name) instanceof String value) {
            try {
                return Optional.of(UUID.fromString(value));
            } catch (IllegalArgumentException e) {
                return Optional.empty();
            }
        }
        return Optional.empty();
    }
}
