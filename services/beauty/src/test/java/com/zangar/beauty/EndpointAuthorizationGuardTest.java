package com.zangar.beauty;

import static org.assertj.core.api.Assertions.assertThat;

import java.util.ArrayList;
import java.util.List;
import java.util.Set;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.core.annotation.AnnotatedElementUtils;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.web.bind.annotation.RequestMethod;
import org.springframework.web.method.HandlerMethod;
import org.springframework.web.servlet.mvc.method.RequestMappingInfo;
import org.springframework.web.servlet.mvc.method.annotation.RequestMappingHandlerMapping;

/** Every API handler must declare a known platform role; the security chain alone only says "authenticated". */
@SpringBootTest
class EndpointAuthorizationGuardTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired
    @Qualifier("requestMappingHandlerMapping")
    RequestMappingHandlerMapping mapping;

    private static final Set<String> ROLES = Set.of("ROLE_consumer", "ROLE_business", "ROLE_pro", "ROLE_control");
    private static final Pattern AUTHORITY = Pattern.compile("^hasAuthority\\('([A-Za-z_]+)'\\)$");
    private static final Pattern ANY_AUTHORITY = Pattern.compile("^hasAnyAuthority\\((.+)\\)$");
    private static final Pattern ROLE_TOKEN = Pattern.compile("'([A-Za-z_]+)'");

    private static final Pattern CONTROL_PERMISSION = Pattern.compile(
            "^hasAuthority\\('ROLE_control'\\) and @operators\\.can\\(authentication, '([A-Z_]+)'\\)$");

    private static boolean permissionExists(String name) {
        return java.util.Arrays.stream(com.zangar.beauty.operators.domain.OperatorPermission.values())
                .anyMatch(p -> p.name().equals(name));
    }

    /** Only the caller's own access may be read with the bare control role; everything else needs a permission. */
    @Test
    void controlOperationsRequireAnOperatorPermission() {
        List<String> offenders = new ArrayList<>();
        for (var entry : mapping.getHandlerMethods().entrySet()) {
            RequestMappingInfo info = entry.getKey();
            if (info.getPathPatternsCondition() == null) continue;
            var paths = info.getPathPatternsCondition().getPatternValues();
            if (paths.stream().noneMatch(p -> p.startsWith("/api/v1/control/")) || paths.contains("/api/v1/control/me")) continue;
            PreAuthorize pre = AnnotatedElementUtils.findMergedAnnotation(entry.getValue().getMethod(), PreAuthorize.class);
            if (pre == null || !CONTROL_PERMISSION.matcher(pre.value()).matches()) offenders.add(paths.toString());
        }
        assertThat(offenders).isEmpty();
    }

    @Test
    void everyApiOperationDeclaresAKnownRole() {
        List<String> offenders = new ArrayList<>();
        int checked = 0;
        for (var entry : mapping.getHandlerMethods().entrySet()) {
            RequestMappingInfo info = entry.getKey();
            HandlerMethod handler = entry.getValue();
            if (info.getPathPatternsCondition() == null) continue;
            if (info.getPathPatternsCondition().getPatternValues().stream().noneMatch(p -> p.startsWith("/api/v1/"))) continue;
            checked++;
            String where = handler.getBeanType().getSimpleName() + "#" + handler.getMethod().getName() + " " + info.getPathPatternsCondition().getPatternValues();
            PreAuthorize pre = AnnotatedElementUtils.findMergedAnnotation(handler.getMethod(), PreAuthorize.class);
            if (pre == null) {
                offenders.add(where + " has no @PreAuthorize");
                continue;
            }
            String rule = pre.value().strip();
            boolean publicPath = info.getPathPatternsCondition().getPatternValues().stream().allMatch(p -> p.startsWith("/api/v1/public/"));
            if (publicPath || "permitAll()".equals(rule)) {
                // Anonymous access exists only as reads under /api/v1/public/.
                if (!publicPath || !"permitAll()".equals(rule)
                        || !info.getMethodsCondition().getMethods().equals(Set.of(RequestMethod.GET))) {
                    offenders.add(where + " is not a public read: " + rule);
                }
                continue;
            }
            Matcher control = CONTROL_PERMISSION.matcher(rule);
            if (control.matches()) {
                if (!permissionExists(control.group(1))) offenders.add(where + " names an unknown permission: " + rule);
                continue;
            }
            Matcher single = AUTHORITY.matcher(rule);
            Matcher any = ANY_AUTHORITY.matcher(rule);
            boolean ok;
            if (single.matches()) {
                ok = ROLES.contains(single.group(1));
            } else if (any.matches()) {
                var tokens = ROLE_TOKEN.matcher(any.group(1)).results().map(r -> r.group(1)).toList();
                ok = !tokens.isEmpty() && tokens.stream().allMatch(ROLES::contains);
            } else {
                ok = false;
            }
            if (!ok) offenders.add(where + " has an unexpected rule: " + rule);
        }
        assertThat(checked).isGreaterThanOrEqualTo(15);
        assertThat(offenders).as("endpoints without an explicit known role").isEmpty();
    }

    @Test
    void controlPathsRequireControlRole() {
        List<String> offenders = new ArrayList<>();
        for (var entry : mapping.getHandlerMethods().entrySet()) {
            RequestMappingInfo info = entry.getKey();
            if (info.getPathPatternsCondition() == null) continue;
            if (info.getPathPatternsCondition().getPatternValues().stream().noneMatch(p -> p.startsWith("/api/v1/control/"))) continue;
            PreAuthorize pre = AnnotatedElementUtils.findMergedAnnotation(entry.getValue().getMethod(), PreAuthorize.class);
            if (pre == null || !pre.value().contains("ROLE_control")) {
                offenders.add(entry.getValue().getMethod().getName());
            }
        }
        assertThat(offenders).isEmpty();
    }
}
