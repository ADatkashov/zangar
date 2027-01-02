package kz.zangar.identity.otp;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;

import java.util.Map;
import org.junit.jupiter.api.Test;

class ClientIpTest {
    @Test void theEdgeHeaderIsUsedOnRenderOrWhenConfiguredAndNowhereElse() {
        assertEquals("CF-Connecting-IP", ClientIp.header(Map.of("RENDER", "true")::get));
        assertEquals("X-Real-IP", ClientIp.header(Map.of("RENDER", "true", "ZANGAR_CLIENT_IP_HEADER", " X-Real-IP ")::get));
        assertNull(ClientIp.header(Map.<String, String>of()::get));
    }

    @Test void onlyASingleAddressReplacesTheConnectionAddress() {
        assertEquals("203.0.113.7", ClientIp.pick("203.0.113.7", "10.0.0.1"));
        assertEquals("2001:db8::7", ClientIp.pick(" 2001:db8::7 ", "10.0.0.1"));
        for (String bad : new String[]{null, "", "203.0.113.7, 198.51.100.9", "someone", "1".repeat(46)}) {
            assertEquals("10.0.0.1", ClientIp.pick(bad, "10.0.0.1"), "value " + bad);
        }
    }
}
