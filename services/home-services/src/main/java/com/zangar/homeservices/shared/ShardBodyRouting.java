package com.zangar.homeservices.shared;

import jakarta.servlet.http.HttpServletRequest;
import java.lang.reflect.Type;
import java.util.Collection;
import java.util.Map;
import java.util.UUID;
import org.springframework.core.MethodParameter;
import org.springframework.http.HttpInputMessage;
import org.springframework.http.converter.HttpMessageConverter;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.web.bind.annotation.ControllerAdvice;
import org.springframework.web.context.request.RequestContextHolder;
import org.springframework.web.context.request.ServletRequestAttributes;
import org.springframework.web.servlet.HandlerMapping;
import org.springframework.web.servlet.mvc.method.annotation.RequestBodyAdviceAdapter;
import tools.jackson.core.JacksonException;
import tools.jackson.databind.ObjectMapper;

/** Binds the shard named inside the request body, once the body is read and before the handler runs. */
@ControllerAdvice
public class ShardBodyRouting extends RequestBodyAdviceAdapter {
    private static final String PHOTOS = "photos=";
    private final Shards shards;
    private final ShardEntities entities;

    private final ShardPhotos photos;
    private final ObjectMapper json;

    ShardBodyRouting(Shards shards, ShardEntities entities, ShardPhotos photos, ObjectMapper json) {
        this.shards = shards;
        this.entities = entities;
        this.photos = photos;
        this.json = json;
    }

    @Override
    public boolean supports(MethodParameter parameter, Type target,
                            Class<? extends HttpMessageConverter<?>> converter) {
        ShardRules.Rule rule = ShardBinding.currentRule();
        return rule != null && shards.several() && (rule.kind() == ShardRules.Kind.BODY
                || rule.kind() == ShardRules.Kind.BODYCITY
                || rule.options().startsWith(PHOTOS));
    }

    @Override
    public Object afterBodyRead(Object body, HttpInputMessage message, MethodParameter parameter, Type target,
                                Class<? extends HttpMessageConverter<?>> converter) {
        ShardRules.Rule rule = ShardBinding.currentRule();
        if (!(RequestContextHolder.getRequestAttributes() instanceof ServletRequestAttributes request)) {
            return body;
        }
        String code = shardNamedBy(rule, body, request.getRequest());
        if (code != null) {
            ShardBinding.bind(request.getRequest(), shards, code);
        }
        if (rule.options().startsWith(PHOTOS) && field(body, "photoIds") instanceof Collection<?> ids
                && SecurityContextHolder.getContext().getAuthentication() != null) {
            photos.bring(rule.options().substring(PHOTOS.length()),
                    SecurityContextHolder.getContext().getAuthentication().getName(), ids, shards.current());
        }
        return body;
    }

    /** For a callback whose handler reads the body itself: called before the handler opens a transaction. */
    public void bindPayment(HttpServletRequest request, String body) {
        ShardRules.Rule rule = ShardBinding.currentRule();
        if (rule != null && rule.kind() == ShardRules.Kind.WEBHOOK && shards.several()) {
            String code = payment(body, request);
            if (code != null) {
                ShardBinding.bind(request, shards, code);
            }
        }
    }

    private String shardNamedBy(ShardRules.Rule rule, Object body, HttpServletRequest request) {
        if (rule.kind() == ShardRules.Kind.BODYCITY && field(body, rule.name()) instanceof String city
                && !city.isBlank()) {
            return shards.shardOfCity(city);
        }
        if (rule.kind() == ShardRules.Kind.BODY && field(body, rule.name()) instanceof UUID id) {
            return entities.shardOf(rule.entity(), id).orElse(null);
        }
        return null;
    }

    /**
     * The shard holding the payment. Nothing is trusted or changed here: the service verifies the signature before it
     * reads anything, and a callback that names no payment stays on the primary, where it is refused.
     */
    private String payment(String body, HttpServletRequest request) {
        Object variables = request.getAttribute(HandlerMapping.URI_TEMPLATE_VARIABLES_ATTRIBUTE);
        String provider = variables instanceof Map<?, ?> map ? String.valueOf(map.get("provider")) : null;
        try {
            var reference = json.readTree(body).get("providerRef");
            return provider == null || reference == null || !reference.isString() ? null
                    : shards.find("SELECT 1 FROM payment_intent WHERE provider = ? AND provider_ref = ?", provider,
                            reference.asString()).orElse(null);
        } catch (JacksonException malformed) {
            return null;
        }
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
