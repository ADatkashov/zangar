package com.zangar.homeservices.web;

import jakarta.servlet.FilterChain;
import java.util.concurrent.atomic.AtomicInteger;
import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.mock.web.MockHttpServletResponse;
import tools.jackson.databind.json.JsonMapper;
import static org.assertj.core.api.Assertions.assertThat;

/** The guest read limit: 180 anonymous requests per minute per IP, authenticated traffic uncounted. */
class PublicReadRateLimitFilterTest {
    @Test void anonymousPublicReadsAreLimitedAfterTheBudget() throws Exception {
        var filter = new PublicReadRateLimitFilter(JsonMapper.builder().build(), 1);
        AtomicInteger chain = new AtomicInteger();
        FilterChain pass = (req, res) -> chain.incrementAndGet();
        MockHttpServletResponse last = null;
        for (int i = 0; i < PublicReadRateLimitFilter.LIMIT_PER_MINUTE + 1; i++) {
            var req = new MockHttpServletRequest("GET", "/api/v1/me/catalog/services");
            req.setRemoteAddr("203.0.113.7");
            last = new MockHttpServletResponse();
            filter.doFilter(req, last, pass);
        }
        assertThat(chain.get()).isEqualTo(PublicReadRateLimitFilter.LIMIT_PER_MINUTE);
        assertThat(last.getStatus()).isEqualTo(429);
        assertThat(last.getContentAsString()).contains("rate_limited");
    }

    @Test void authenticatedAndPersonalTrafficIsNotLimited() throws Exception {
        var filter = new PublicReadRateLimitFilter(JsonMapper.builder().build(), 1);
        AtomicInteger chain = new AtomicInteger();
        FilterChain pass = (req, res) -> chain.incrementAndGet();
        for (int i = 0; i < PublicReadRateLimitFilter.LIMIT_PER_MINUTE + 5; i++) {
            var authed = new MockHttpServletRequest("GET", "/api/v1/me/catalog/services");
            authed.setRemoteAddr("203.0.113.8");
            authed.addHeader("Authorization", "Bearer x");
            filter.doFilter(authed, new MockHttpServletResponse(), pass);
            var personal = new MockHttpServletRequest("GET", "/api/v1/me/favorites");
            personal.setRemoteAddr("203.0.113.8");
            filter.doFilter(personal, new MockHttpServletResponse(), pass);
        }
        assertThat(chain.get()).isEqualTo(2 * (PublicReadRateLimitFilter.LIMIT_PER_MINUTE + 5));
    }

    @Test
    void behindAProxyTheAddressItSawIsLimitedAndNotTheOnesTheCallerWrote() {
        var request = new MockHttpServletRequest("GET", "/api/v1/services");
        request.setRemoteAddr("10.0.0.1");
        request.addHeader("X-Forwarded-For", "1.2.3.4, 198.51.100.7");
        var mapper = JsonMapper.builder().build();
        assertThat(new PublicReadRateLimitFilter(mapper, 1).clientAddress(request)).isEqualTo("198.51.100.7");
        assertThat(new PublicReadRateLimitFilter(mapper, 2).clientAddress(request)).isEqualTo("1.2.3.4");
        assertThat(new PublicReadRateLimitFilter(mapper, 0).clientAddress(request)).isEqualTo("10.0.0.1");
    }
}
