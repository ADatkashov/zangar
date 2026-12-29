package com.zangar.homeservices.shared;

import java.lang.reflect.Type;
import java.util.UUID;
import org.springframework.core.MethodParameter;
import org.springframework.http.HttpInputMessage;
import org.springframework.http.converter.HttpMessageConverter;
import org.springframework.web.bind.annotation.ControllerAdvice;
import org.springframework.web.context.request.RequestContextHolder;
import org.springframework.web.context.request.ServletRequestAttributes;
import org.springframework.web.servlet.mvc.method.annotation.RequestBodyAdviceAdapter;

/** Binds the shard named inside the request body, once the body is read and before the handler runs. */
@ControllerAdvice
public class ShardBodyRouting extends RequestBodyAdviceAdapter {
    private final Shards shards;
    private final ShardEntities entities;

    ShardBodyRouting(Shards shards, ShardEntities entities) {
        this.shards = shards;
        this.entities = entities;
    }

    @Override
    public boolean supports(MethodParameter parameter, Type target,
                            Class<? extends HttpMessageConverter<?>> converter) {
        ShardRules.Rule rule = ShardBinding.currentRule();
        return rule != null && (rule.kind() == ShardRules.Kind.BODY || rule.kind() == ShardRules.Kind.BODYCITY);
    }

    @Override
    public Object afterBodyRead(Object body, HttpInputMessage message, MethodParameter parameter, Type target,
                                Class<? extends HttpMessageConverter<?>> converter) {
        ShardRules.Rule rule = ShardBinding.currentRule();
        Object value = field(body, rule.name());
        String code = null;
        if (rule.kind() == ShardRules.Kind.BODYCITY && value instanceof String city && !city.isBlank()) {
            code = shards.shardOfCity(city);
        } else if (rule.kind() == ShardRules.Kind.BODY && value instanceof UUID id) {
            code = entities.shardOf(rule.entity(), id).orElse(null);
        }
        if (code != null && RequestContextHolder.getRequestAttributes() instanceof ServletRequestAttributes request) {
            ShardBinding.bind(request.getRequest(), shards, code);
        }
        return body;
    }

    private static Object field(Object body, String name) {
        try {
            var accessor = body.getClass().getMethod(name);
            accessor.setAccessible(true);
            return accessor.invoke(body);
        } catch (ReflectiveOperationException e) {
            throw new IllegalStateException("request body has no field " + name, e);
        }
    }
}
