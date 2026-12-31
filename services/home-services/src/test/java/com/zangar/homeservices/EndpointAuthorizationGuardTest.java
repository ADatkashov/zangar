package com.zangar.homeservices;

import java.util.ArrayList;
import java.util.List;
import java.util.Set;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.core.annotation.AnnotatedElementUtils;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.web.method.HandlerMethod;
import org.springframework.web.servlet.mvc.method.RequestMappingInfo;
import org.springframework.web.servlet.mvc.method.annotation.RequestMappingHandlerMapping;
import static org.assertj.core.api.Assertions.assertThat;

/**
 * Guard against an endpoint that ships open to every authenticated user: the chain only says "authenticated", the role check is the
 * method annotation. Every /api/v1 handler must declare exactly one known role in @PreAuthorize.
 */
@SpringBootTest
class EndpointAuthorizationGuardTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired @org.springframework.beans.factory.annotation.Qualifier("requestMappingHandlerMapping") RequestMappingHandlerMapping mapping;

    private static final Set<String> ROLES = Set.of("ROLE_consumer", "ROLE_business", "ROLE_pro", "ROLE_control");

    private static final Set<String> PUBLIC_READS = Set.of(
            "/api/v1/me/home", "/api/v1/me/home/sections/{key}", "/api/v1/me/catalog/masters/{id}",
            "/api/v1/me/catalog/categories", "/api/v1/me/catalog/services", "/api/v1/me/catalog/services/{id}",
            "/api/v1/me/catalog/masters", "/api/v1/me/catalog/companies",
            "/api/v1/me/geo/city", "/api/v1/me/geo/cities", "/api/v1/me/geo/search", "/api/v1/me/geo/reverse",
            "/api/v1/services", "/api/v1/services/{id}", "/api/v1/categories", "/api/v1/verticals",
            "/api/v1/me/catalog/services/{id}/reviews", "/api/v1/me/catalog/masters/{id}/reviews");
    // ADR-016: Control endpoints may narrow the realm role with an operator permission (default deny, evaluated server-side).
    private static final String CAN = "@operators\\.can\\(authentication, '[A-Z_]+'\\)";
    private static final Pattern CONTROL_PERMISSION = Pattern.compile(
            "^hasAuthority\\('ROLE_control'\\) and (" + CAN + "|\\(" + CAN + " or " + CAN + "\\))$");
    private static final Pattern AUTHORITY = Pattern.compile("^hasAuthority\\('([A-Za-z_]+)'\\)$");
    // Multi-role reads (e.g. ETA for both customer and specialist) are explicit too: every listed role must be known.
    private static final Pattern ANY_AUTHORITY = Pattern.compile("^hasAnyAuthority\\((.+)\\)$");
    private static final Pattern ROLE_TOKEN = Pattern.compile("'([A-Za-z_]+)'");

    @Test void everyApiOperationDeclaresExactlyOneKnownRole() {
        List<String> offenders = new ArrayList<>();
        int checked = 0;
        for (var e : mapping.getHandlerMethods().entrySet()) {
            RequestMappingInfo info = e.getKey();
            HandlerMethod h = e.getValue();
            if (info.getPathPatternsCondition() == null) continue;
            boolean api = info.getPathPatternsCondition().getPatternValues().stream().anyMatch(p -> p.startsWith("/api/v1/"));
            if (!api) continue;
            checked++;
            String where = h.getBeanType().getSimpleName() + "#" + h.getMethod().getName() + " " + info.getPathPatternsCondition().getPatternValues();
            // The single machine-to-machine exception: signed PSP webhooks carry no JWT and are
            // authenticated by HMAC inside the handler (permitAll for that path only in SecurityConfig).
            boolean webhook = info.getPathPatternsCondition().getPatternValues().stream()
                    .allMatch(p -> p.equals("/api/v1/payments/webhooks/{provider}"));
            PreAuthorize pre = AnnotatedElementUtils.findMergedAnnotation(h.getMethod(), PreAuthorize.class);
            if (webhook) {
                if (pre != null) offenders.add(where + " is the signed webhook and must not declare a role");
                continue;
            }
            // Guest Mode exception: the public catalog reads are anonymous GETs (permitAll in SecurityConfig);
            // a role annotation there would 403 guests, so they must declare none.
            // Deep links are opened and counted before sign-in (permitAll in SecurityConfig).
            boolean deepLink = info.getPathPatternsCondition().getPatternValues().stream()
                    .allMatch(p -> p.equals("/api/v1/links/{code}") || p.equals("/api/v1/links/{code}/events"));
            if (deepLink) {
                if (pre != null) offenders.add(where + " is a public deep link endpoint and must not declare a role");
                continue;
            }
            boolean publicRead = info.getPathPatternsCondition().getPatternValues().stream().allMatch(PUBLIC_READS::contains)
                    && info.getMethodsCondition().getMethods().stream().allMatch(m -> m == org.springframework.web.bind.annotation.RequestMethod.GET);
            if (publicRead) {
                if (pre != null) offenders.add(where + " is a public guest read and must not declare a role");
                continue;
            }
            if (pre == null) {
                offenders.add(where + " has no @PreAuthorize");
                continue;
            }
            String rule = pre.value().strip();
            Matcher m = AUTHORITY.matcher(rule);
            Matcher any = ANY_AUTHORITY.matcher(rule);
            boolean applicantPath = info.getPathPatternsCondition().getPatternValues().stream()
                    .allMatch(p -> p.equals("/api/v1/business-onboarding") || p.startsWith("/api/v1/business-onboarding/"));
            boolean ok;
            if (CONTROL_PERMISSION.matcher(rule).matches()) {
                ok = !applicantPath;
            } else if (m.matches()) {
                ok = applicantPath ? "ROLE_business_applicant".equals(m.group(1)) : ROLES.contains(m.group(1));
            } else if (any.matches() && !applicantPath) {
                var tokens = ROLE_TOKEN.matcher(any.group(1)).results().map(r -> r.group(1)).toList();
                ok = !tokens.isEmpty() && tokens.stream().allMatch(ROLES::contains);
            } else {
                ok = false;
            }
            if (!ok) {
                offenders.add(where + " has an unexpected rule: " + pre.value());
            }
        }
        assertThat(checked).as("operations checked").isGreaterThan(40);
        assertThat(offenders).as("endpoints without an explicit single role").isEmpty();
    }

    @Test void controlPathsRequireTheControlRoleAndAnOperatorPermission() {
        List<String> offenders = new ArrayList<>();
        for (var e : mapping.getHandlerMethods().entrySet()) {
            if (e.getKey().getPathPatternsCondition() == null) continue;
            boolean control = e.getKey().getPathPatternsCondition().getPatternValues().stream().anyMatch(p -> p.startsWith("/api/v1/control/"));
            if (!control) continue;
            PreAuthorize pre = AnnotatedElementUtils.findMergedAnnotation(e.getValue().getMethod(), PreAuthorize.class);
            // /control/me only reports the caller's own permissions.
            boolean me = e.getKey().getPathPatternsCondition().getPatternValues().stream().allMatch("/api/v1/control/me"::equals);
            boolean ok = pre != null && (me ? pre.value().equals("hasAuthority('ROLE_control')")
                    : CONTROL_PERMISSION.matcher(pre.value().strip()).matches());
            if (!ok) offenders.add(e.getValue().getBeanType().getSimpleName() + "#" + e.getValue().getMethod().getName());
        }
        assertThat(offenders).as("control endpoints without an operator permission check").isEmpty();
    }
}
