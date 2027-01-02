package com.zangar.homeservices;

import com.zangar.homeservices.web.CorrelationIdFilter;
import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockFilterChain;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.mock.web.MockHttpServletResponse;
import static org.assertj.core.api.Assertions.assertThat;

class CorrelationIdFilterTest {
    @Test void generatesIdWhenMissingAndClearsMdc() throws Exception {
        var res = new MockHttpServletResponse();
        new CorrelationIdFilter().doFilter(new MockHttpServletRequest(), res, new MockFilterChain());
        assertThat(res.getHeader("X-Correlation-Id")).hasSize(36);
        assertThat(CorrelationIdFilter.current()).isNull();
    }

    @Test void legacyResponseIdIsNeverCopiedIntoLogsEvenOnFailure() {
        var req = new MockHttpServletRequest();
        req.addHeader(CorrelationIdFilter.HEADER, "opaque_legacy");
        var res = new MockHttpServletResponse();
        org.junit.jupiter.api.Assertions.assertThrows(java.io.IOException.class, () ->
                new CorrelationIdFilter().doFilter(req, res, (request, response) -> {
                    assertThat(CorrelationIdFilter.current()).isEqualTo("opaque_legacy");
                    assertThat(java.util.UUID.fromString(org.slf4j.MDC.get("correlationId")).version()).isEqualTo(4);
                    throw new java.io.IOException();
                }));
        assertThat(org.slf4j.MDC.get("correlationId")).isNull();
        assertThat(CorrelationIdFilter.current()).isNull();
    }
}
