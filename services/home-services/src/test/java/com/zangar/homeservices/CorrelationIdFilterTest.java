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
}
