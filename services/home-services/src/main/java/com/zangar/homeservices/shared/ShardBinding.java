package com.zangar.homeservices.shared;

import com.zangar.dbrouting.domain.DomainRouting;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.web.context.request.RequestAttributes;
import org.springframework.web.context.request.RequestContextHolder;

/** The shard a request is bound to beyond the primary; released when the request ends. */
final class ShardBinding {
    static final String BINDING = ShardBinding.class.getName() + ".binding";
    static final String RULE = ShardBinding.class.getName() + ".rule";

    private ShardBinding() { }

    static void bind(HttpServletRequest request, Shards shards, String code) {
        release(request);
        request.setAttribute(BINDING, shards.router().bind(code));
    }

    static void release(HttpServletRequest request) {
        if (request.getAttribute(BINDING) instanceof DomainRouting.Binding binding) {
            request.removeAttribute(BINDING);
            binding.close();
        }
    }

    static ShardRules.Rule currentRule() {
        RequestAttributes request = RequestContextHolder.getRequestAttributes();
        return request == null ? null
                : (ShardRules.Rule) request.getAttribute(RULE, RequestAttributes.SCOPE_REQUEST);
    }
}
