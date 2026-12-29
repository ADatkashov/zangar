package com.zangar.homeservices.shared;

import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;
import java.util.Map;
import org.aopalliance.intercept.MethodInterceptor;
import org.aopalliance.intercept.MethodInvocation;
import org.springframework.aop.Advisor;
import org.springframework.aop.ProxyMethodInvocation;
import org.springframework.aop.support.DefaultPointcutAdvisor;
import org.springframework.aop.support.annotation.AnnotationMatchingPointcut;
import org.springframework.beans.factory.config.BeanDefinition;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.context.annotation.Role;
import org.springframework.core.DefaultParameterNameDiscoverer;
import org.springframework.core.Ordered;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.web.bind.annotation.RestController;

/**
 * Runs a handler marked {@code fan} or {@code each} once per shard, after the method security check, and merges what
 * it returns. A shard that cannot answer fails the request: a partial answer would look complete.
 *
 * <p>Paged handlers ({@code page=<offset or page>,<size>} with {@code items=<field>}) are asked for the first pages of
 * each shard until the requested one is covered.
 */
@Configuration(proxyBeanMethods = false)
public class ShardFanOut {
    private static final org.slf4j.Logger LOG = org.slf4j.LoggerFactory.getLogger(ShardFanOut.class);

    @Bean
    @Role(BeanDefinition.ROLE_INFRASTRUCTURE)
    static Advisor shardFanOutAdvisor(org.springframework.beans.factory.ObjectProvider<Shards> shards,
                                      org.springframework.beans.factory.ObjectProvider<ShardUnion> union) {
        MethodInterceptor interceptor = invocation -> {
            ShardRules.Rule rule = ShardBinding.currentRule();
            if (rule != null && rule.kind() == ShardRules.Kind.UNION && shards.getObject().several()) {
                var proxied = (ProxyMethodInvocation) invocation;
                return union.getObject().run(invocation.getMethod().toGenericString(),
                        () -> proxied.invocableClone().proceed());
            }
            return run(shards.getObject(), (ProxyMethodInvocation) invocation);
        };
        var advisor = new DefaultPointcutAdvisor(
                AnnotationMatchingPointcut.forClassAnnotation(RestController.class), interceptor);
        // Inside method security, which decides once.
        advisor.setOrder(Ordered.LOWEST_PRECEDENCE);
        return advisor;
    }

    /** Scheduled jobs have no request to take a shard from: the primary, or every shard with {@link EveryShard}. */
    @Bean
    @Role(BeanDefinition.ROLE_INFRASTRUCTURE)
    static Advisor shardJobAdvisor(org.springframework.beans.factory.ObjectProvider<Shards> provider) {
        MethodInterceptor interceptor = invocation -> job(provider.getObject(), (ProxyMethodInvocation) invocation);
        return new DefaultPointcutAdvisor(AnnotationMatchingPointcut.forMethodAnnotation(Scheduled.class), interceptor);
    }

    private static Object job(Shards shards, ProxyMethodInvocation invocation) throws Throwable {
        if (!shards.several()) {
            return invocation.proceed();
        }
        if (!invocation.getMethod().isAnnotationPresent(EveryShard.class)) {
            return call(shards, shards.primary(), invocation);
        }
        RuntimeException failure = null;
        for (String code : shards.codes()) {
            try {
                call(shards, code, invocation.invocableClone());
            } catch (RuntimeException e) {
                LOG.warn("job {} failed on shard {}: {}", invocation.getMethod().getName(), code,
                        e.getClass().getSimpleName());
                failure = e;
            }
        }
        if (failure != null) {
            throw failure;
        }
        return null;
    }

    private static Object run(Shards shards, ProxyMethodInvocation invocation) throws Throwable {
        ShardRules.Rule rule = ShardBinding.currentRule();
        boolean fan = rule != null && (rule.kind() == ShardRules.Kind.FAN
                || rule.kind() == ShardRules.Kind.EACH
                || rule.kind() == ShardRules.Kind.PARAM && argument(invocation, rule.name()) == null);
        if (!fan || !shards.several()) {
            return invocation.proceed();
        }
        Map<String, String> options = ShardMerge.options(rule.options());
        if (options.containsKey("page")) {
            return paged(shards, invocation, rule.options(), options);
        }
        List<Object> parts = new ArrayList<>();
        for (String code : shards.codes()) {
            parts.add(call(shards, code, invocation.invocableClone()));
        }
        if (rule.kind() == ShardRules.Kind.EACH) {
            return parts.getFirst();
        }
        ShardMerge merge = ShardMerge.of(rule.options());
        Object merged = merge.merge(parts);
        return options.containsKey("cursor") ? withCursor(parts, merged, invocation, options) : merged;
    }

    private static Object call(Shards shards, String code, MethodInvocation invocation) throws Throwable {
        try (var binding = shards.router().bind(code)) {
            return invocation.proceed();
        }
    }

    private static int index(MethodInvocation invocation, String name) {
        String[] names = new DefaultParameterNameDiscoverer().getParameterNames(invocation.getMethod());
        int index = names == null ? -1 : Arrays.asList(names).indexOf(name);
        if (index < 0) {
            throw new IllegalStateException("no parameter " + name + " on " + invocation.getMethod().getName());
        }
        return index;
    }

    private static Object argument(MethodInvocation invocation, String name) {
        return invocation.getArguments()[index(invocation, name)];
    }

    private static Object paged(Shards shards, ProxyMethodInvocation invocation, String text,
                                Map<String, String> options) throws Throwable {
        String[] names = options.get("page").split(",");
        String items = options.get("items");
        int position = index(invocation, names[0]);
        int size = (Integer) argument(invocation, names[1]);
        int from = (Integer) invocation.getArguments()[position];
        boolean byOffset = "offset".equals(names[0]);
        // Page numbers start at 1. Rows of the merged list before the requested ones:
        long skip = byOffset ? from : (long) Math.max(from - 1, 0) * size;
        long wanted = skip + size;
        List<Object> parts = new ArrayList<>();
        for (String code : shards.codes()) {
            List<Object> rows = new ArrayList<>();
            Object head = null;
            boolean full = true;
            for (int number = 0; full && rows.size() < wanted; number++) {
                var next = invocation.invocableClone(invocation.getArguments().clone());
                next.getArguments()[position] = byOffset ? number * size : number + 1;
                Object part = call(shards, code, next);
                head = head == null ? part : head;
                List<?> page = items == null ? (List<?>) part : (List<?>) ShardMerge.value(part, items);
                rows.addAll(page);
                full = size > 0 && page.size() >= size;
            }
            parts.add(items == null ? rows : with(head, items, rows));
        }
        Object merged = ShardMerge.of(text).merge(parts);
        if (items == null) {
            return ((List<?>) merged).stream().skip(skip).limit(size).toList();
        }
        List<?> all = (List<?>) ShardMerge.value(merged, items);
        Object result = with(merged, items, all.stream().skip(skip).limit(size).toList());
        for (var component : result.getClass().getRecordComponents()) {
            if ("more".equals(component.getName())) {
                result = with(result, "more", all.size() > wanted
                        || Boolean.TRUE.equals(ShardMerge.value(merged, "more")));
            } else if (component.getName().equals(names[0]) || component.getName().equals(names[1])) {
                result = with(result, component.getName(), ShardMerge.value(parts.getFirst(), component.getName()));
            }
        }
        return result;
    }

    /** The next cursor after the last row the merged page keeps, when any shard or the merge left rows behind. */
    private static Object withCursor(List<Object> parts, Object merged, MethodInvocation invocation,
                                     Map<String, String> options) {
        String items = options.get("items");
        List<?> all = (List<?>) ShardMerge.value(merged, items);
        int size = (Integer) argument(invocation, options.get("cursor"));
        boolean more = all.size() > size
                || parts.stream().anyMatch(p -> ShardMerge.value(p, "nextCursor") != null);
        List<?> kept = all.stream().limit(size).toList();
        Object result = with(merged, items, kept);
        return with(result, "nextCursor", more && !kept.isEmpty() ? ShardMerge.cursor(kept.getLast()) : null);
    }

    private static Object with(Object record, String name, Object replacement) {
        var components = record.getClass().getRecordComponents();
        Object[] values = new Object[components.length];
        for (int i = 0; i < components.length; i++) {
            values[i] = components[i].getName().equals(name) ? replacement
                    : ShardMerge.value(record, components[i].getName());
        }
        return ShardMerge.construct(record.getClass(), values);
    }
}
