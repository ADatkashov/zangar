package com.zangar.homeservices.web;

import jakarta.servlet.FilterChain;
import java.util.concurrent.atomic.AtomicInteger;
import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.mock.web.MockHttpServletResponse;
import tools.jackson.databind.json.JsonMapper;
import static org.assertj.core.api.Assertions.assertThat;

/** Write limits: per-token budget (keyed by token hash), a global ceiling, reads/webhooks exempt. */
class WriteRateLimitFilterTest {
    private final AtomicInteger chain = new AtomicInteger();
    private final FilterChain pass = (req, res) -> chain.incrementAndGet();

    private MockHttpServletRequest write(String path, String token) {
        var req = new MockHttpServletRequest("POST", path);
        if (token != null) req.addHeader("Authorization", "Bearer " + token);
        return req;
    }

    @Test void tokenWritesAreLimitedAfterTheBudgetOtherTokensUnaffected() throws Exception {
        var filter = new WriteRateLimitFilter(JsonMapper.builder().build(), e -> {}, 3, 0, 0);
        MockHttpServletResponse last = null;
        for (int i = 0; i < 4; i++) {
            last = new MockHttpServletResponse();
            filter.doFilter(write("/api/v1/me/notifications/read", "token-a"), last, pass);
        }
        assertThat(chain.get()).isEqualTo(3);
        assertThat(last.getStatus()).isEqualTo(429);
        assertThat(last.getContentAsString()).contains("rate_limited");
        // a different token has its own bucket; the same token under a forged new value is a new bucket too
        filter.doFilter(write("/api/v1/me/orders", "token-b"), new MockHttpServletResponse(), pass);
        assertThat(chain.get()).isEqualTo(4);
    }

    @Test void globalCeilingTripsAcrossTokens() throws Exception {
        var filter = new WriteRateLimitFilter(JsonMapper.builder().build(), e -> {}, 0, 5, 0);
        MockHttpServletResponse last = null;
        for (int i = 0; i < 6; i++) {
            last = new MockHttpServletResponse();
            filter.doFilter(write("/api/v1/me/notifications/read", "token-" + i), last, pass);
        }
        assertThat(chain.get()).isEqualTo(5);
        assertThat(last.getStatus()).isEqualTo(429);
        // anonymous writes (no bearer) still count toward the global ceiling
        filter.doFilter(write("/api/v1/me/notifications/read", null), new MockHttpServletResponse(), pass);
        assertThat(chain.get()).isEqualTo(5);
    }

    @Test void readsAndWebhooksAreNotCounted() throws Exception {
        var filter = new WriteRateLimitFilter(JsonMapper.builder().build(), e -> {}, 2, 3, 0);
        for (int i = 0; i < 10; i++) {
            filter.doFilter(new MockHttpServletRequest("GET", "/api/v1/me/orders"), new MockHttpServletResponse(), pass);
            filter.doFilter(write("/api/v1/payments/webhooks/mock", null), new MockHttpServletResponse(), pass);
        }
        assertThat(chain.get()).isEqualTo(20);
    }

    @Test void zeroLimitsDisableTheFilter() throws Exception {
        var filter = new WriteRateLimitFilter(JsonMapper.builder().build(), e -> {}, 0, 0, 0);
        for (int i = 0; i < 10; i++) {
            filter.doFilter(write("/api/v1/me/notifications/read", "token-a"), new MockHttpServletResponse(), pass);
        }
        assertThat(chain.get()).isEqualTo(10);
    }

    @Test void requestsOverTheCallerBudgetDoNotConsumeTheGlobalCeiling() throws Exception {
        var filter = new WriteRateLimitFilter(JsonMapper.builder().build(), e -> {}, 2, 3, 0);
        for (int i = 0; i < 20; i++) {
            filter.doFilter(write("/api/v1/me/notifications/read", "noisy"), new MockHttpServletResponse(), pass);
        }
        filter.doFilter(write("/api/v1/me/notifications/read", "quiet"), new MockHttpServletResponse(), pass);
        assertThat(chain.get()).isEqualTo(3);
    }

    @Test void anAuthenticatedCallerKeepsOneBudgetAcrossTokens() throws Exception {
        var filter = new WriteRateLimitFilter(JsonMapper.builder().build(), e -> {}, 2, 0, 0);
        for (int i = 0; i < 3; i++) {
            var req = write("/api/v1/me/notifications/read", "token-" + i);
            req.setUserPrincipal(() -> "subject-1");
            filter.doFilter(req, new MockHttpServletResponse(), pass);
        }
        assertThat(chain.get()).isEqualTo(2);
    }

    @Test void anonymousLinkCountingNeverUsesUpTheSignedInCeiling() throws Exception {
        var filter = new WriteRateLimitFilter(JsonMapper.builder().build(), e -> {}, 0, 3, 5);
        MockHttpServletResponse last = null;
        for (int i = 0; i < 20; i++) {
            var req = write("/api/v1/links/promo-1/events", null);
            req.setRemoteAddr("203.0.113." + i);
            last = new MockHttpServletResponse();
            filter.doFilter(req, last, pass);
        }
        assertThat(chain.get()).as("anonymous ceiling").isEqualTo(5);
        assertThat(last.getStatus()).isEqualTo(429);
        for (int i = 0; i < 3; i++) {
            filter.doFilter(write("/api/v1/me/orders", "signed-in"), new MockHttpServletResponse(), pass);
        }
        assertThat(chain.get()).isEqualTo(8);
    }
}
