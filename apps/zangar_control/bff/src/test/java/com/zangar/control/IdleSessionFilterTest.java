package com.zangar.control;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneOffset;
import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockFilterChain;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.mock.web.MockHttpServletResponse;
import org.springframework.mock.web.MockHttpSession;

class IdleSessionFilterTest {
    private Instant now = Instant.parse("2027-01-01T00:00:00Z");
    private final IdleSessionFilter filter = new IdleSessionFilter(Duration.ofMinutes(30), new Clock() {
        @Override public ZoneOffset getZone() { return ZoneOffset.UTC; }
        @Override public Clock withZone(java.time.ZoneId zone) { return this; }
        @Override public Instant instant() { return now; }
    });

    private int send(MockHttpSession session, int minutesLater, boolean background) throws Exception {
        now = now.plus(Duration.ofMinutes(minutesLater));
        var request = new MockHttpServletRequest("GET", "/api/v1/control/orders");
        request.setSession(session);
        if (background) request.addHeader(IdleSessionFilter.BACKGROUND, "1");
        var response = new MockHttpServletResponse();
        filter.doFilter(request, response, new MockFilterChain());
        return response.getStatus();
    }

    @Test void backgroundReloadsDoNotKeepAnUnattendedSessionAlive() throws Exception {
        var session = new MockHttpSession();
        assertEquals(200, send(session, 0, false));
        assertEquals(200, send(session, 20, true));
        assertEquals(401, send(session, 10, true));
        assertTrue(session.isInvalid());
    }

    @Test void thePersonsOwnRequestsStillDo() throws Exception {
        var session = new MockHttpSession();
        send(session, 0, false);
        assertEquals(200, send(session, 25, false));
        assertEquals(200, send(session, 25, true));
        assertFalse(session.isInvalid());
    }
}
