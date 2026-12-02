package kz.zangar.identity.otp;

import static org.junit.jupiter.api.Assertions.*;
import org.junit.jupiter.api.Test;

/**
 * Contract every SmsProvider implementation must pass. A future real provider adds a subclass pointing at a SANDBOX endpoint
 * (never real customer numbers: synthetic +7000... test numbers only).
 */
abstract class SmsProviderContract {
    abstract SmsProvider provider();

    static final String TEST_NUMBER = "+70000000001";

    @Test void hasStableLowCardinalityId() {
        assertTrue(provider().id().matches("[a-z][a-z0-9-]{1,30}"));
    }

    @Test void acceptsAValidSendAndReturnsAMessageId() throws Exception {
        String mid = provider().submit("k-contract-1", TEST_NUMBER, "ZANGAR: 123456");
        assertNotNull(mid);
        assertFalse(mid.isBlank());
    }

    @Test void statusIsAlwaysAKnownEnum() throws Exception {
        String mid = provider().submit("k-contract-2", TEST_NUMBER, "ZANGAR: 123456");
        assertNotNull(provider().status(mid));
    }

    @Test void exceptionsNeverContainTheMessageTextOrNumber() {
        try { provider().submit("k-contract-3", "not-a-number", "ZANGAR: 999999"); }
        catch (Exception e) {
            String all = e.toString() + (e.getCause() == null ? "" : e.getCause());
            assertFalse(all.contains("999999") || all.contains("not-a-number"), "error leaks PII or the code");
        }
    }
}
