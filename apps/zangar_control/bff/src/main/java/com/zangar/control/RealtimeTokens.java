package com.zangar.control;

import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import jakarta.servlet.http.HttpSession;
import java.lang.reflect.Proxy;
import java.time.Duration;
import java.util.Objects;
import org.springframework.security.core.Authentication;
import org.springframework.security.oauth2.core.OAuth2AuthorizationException;
import org.springframework.security.oauth2.client.*;
import org.springframework.security.oauth2.client.web.OAuth2AuthorizedClientRepository;
import org.springframework.web.util.WebUtils;

/** The operator session's token outside a request, renewed with the refresh token the session already holds. */
final class RealtimeTokens {
    /**
     * Earlier than the 60 s at which API requests renew: while a relay is open it renews first, so two parties do not
     * present the same single-use refresh token.
     */
    static final Duration RENEW_BEFORE = Duration.ofSeconds(90);

    private final OAuth2AuthorizedClientRepository clients;
    private final OAuth2AuthorizedClientProvider renewal;
    private final ControlAccess access;

    RealtimeTokens(OAuth2AuthorizedClientRepository clients, OAuth2AuthorizedClientProvider renewal, ControlAccess access) {
        this.clients = clients;
        this.renewal = renewal;
        this.access = access;
    }

    /** A token that passes the same checks as an API request, or null when the session may no longer use one. */
    String current(HttpSession session, Authentication operator) {
        try {
            synchronized (WebUtils.getSessionMutex(session)) {
                var client = renewed(session, operator);
                if (client == null || !Objects.equals(client.getPrincipalName(), operator.getName())
                        || !access.allowed(client)) return null;
                return client.getAccessToken().getTokenValue();
            }
        } catch (IllegalStateException invalidated) {
            return null;
        }
    }

    private OAuth2AuthorizedClient renewed(HttpSession session, Authentication operator) {
        HttpServletRequest request = only(HttpServletRequest.class, session);
        OAuth2AuthorizedClient held = clients.loadAuthorizedClient("control", operator, request);
        if (held == null) return null;
        try {
            var fresh = renewal.authorize(OAuth2AuthorizationContext.withAuthorizedClient(held).principal(operator).build());
            if (fresh == null) return held;
            clients.saveAuthorizedClient(fresh, operator, request, only(HttpServletResponse.class, session));
            return fresh;
        } catch (OAuth2AuthorizationException failure) {
            // A refused refresh token is final; anything else is tried again while the access token lasts.
            if (!"invalid_grant".equals(failure.getError().getErrorCode())) return held;
            clients.removeAuthorizedClient("control", operator, request, only(HttpServletResponse.class, session));
            return null;
        }
    }

    /** The session-backed repository asks a request only for its session; there is no request here. */
    private static <T> T only(Class<T> type, HttpSession session) {
        return type.cast(Proxy.newProxyInstance(type.getClassLoader(), new Class<?>[] {type}, (proxy, method, args) -> {
            if ("getSession".equals(method.getName())) return session;
            throw new UnsupportedOperationException(method.getName());
        }));
    }
}
