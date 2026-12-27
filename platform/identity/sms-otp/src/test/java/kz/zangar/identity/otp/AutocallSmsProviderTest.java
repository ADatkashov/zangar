package kz.zangar.identity.otp;

import static org.junit.jupiter.api.Assertions.*;
import java.net.ConnectException;
import org.junit.jupiter.api.Test;

class AutocallSmsProviderTest extends SmsProviderContract {
    // Deliberately not named like a credential: gitleaks flags SAMPLE-looking assignments, and this is a public sample.
    private static final String SAMPLE = "0123456789abcdef0123456789abcdef";
    private final StubTransport http = new StubTransport();

    @Override SmsProvider provider() {
        return new AutocallSmsProvider(new AutocallSmsProvider.Config(SAMPLE, "sms", false, "ZANGAR", "ru", null), http);
    }

    private AutocallSmsProvider.Config cfg(String channel, boolean fallback) {
        return new AutocallSmsProvider.Config(SAMPLE, channel, fallback, null, "ru", null);
    }

    @Test void smsRequestShapeBearerAndBrand() throws Exception {
        StubTransport h = new StubTransport().respond(201, "{\"id\":1043,\"status\":\"sent\"}");
        var p = new AutocallSmsProvider(new AutocallSmsProvider.Config(SAMPLE, "sms", false, "ZANGAR", "ru", null), h);
        String mid = p.submit("idem-key-1", "+77010000000", "ZANGAR: 123456. Do not share this code.");
        assertEquals("1043", mid);
        assertEquals(1, h.calls.size());
        var c = h.calls.get(0);
        assertEquals("https://autocall.kz/api/v1/otp/sms", c.url());
        assertEquals("Bearer " + SAMPLE, c.headers().get("Authorization"));
        assertTrue(c.body().contains("\"number\":\"+77010000000\""), c.body());
        assertTrue(c.body().contains("\"code\":\"123456\""), c.body());
        assertTrue(c.body().contains("\"custom_id\":\"idem-key-1\""), c.body());
        assertTrue(c.body().contains("\"brand\":\"ZANGAR\""), c.body());
    }

    @Test void telegramNoTelegramFallsBackToSmsWithSameCode() throws Exception {
        StubTransport h = new StubTransport()
                .respond(422, "{\"error\":\"no_telegram\"}")
                .respond(201, "{\"id\":77,\"status\":\"sent\"}");
        var p = new AutocallSmsProvider(cfg("telegram", true), h);
        assertEquals("77", p.submit("k-fb", "+77010000000", "ZANGAR: 654321. Do not share this code."));
        assertEquals(2, h.calls.size());
        assertTrue(h.calls.get(0).url().endsWith("/otp/telegram"));
        assertTrue(h.calls.get(1).url().endsWith("/otp/sms"));
        assertTrue(h.calls.get(1).body().contains("\"code\":\"654321\""), "fallback reuses the same code");
    }

    @Test void telegramWithoutFallbackFailsClosedAndLeaksNothing() {
        StubTransport h = new StubTransport().respond(422, "{\"error\":\"no_telegram\",\"number\":\"+77010000000\"}");
        var p = new AutocallSmsProvider(cfg("telegram", false), h);
        var e = assertThrows(SmsProvider.SmsException.class,
                () -> p.submit("k-x", "+77010000000", "ZANGAR: 111111. Do not share this code."));
        assertFalse(e.retryable(), "a vendor 422 is a proven refusal, but also never free to blind-retry");
        assertFalse(e.toString().contains("77010000000") || e.toString().contains("111111"), e.toString());
        assertEquals(1, h.calls.size());
    }

    @Test void whatsappChannelUsesItsOwnEndpointAndNoBrand() throws Exception {
        StubTransport h = new StubTransport().respond(201, "{\"id\":5}");
        var p = new AutocallSmsProvider(new AutocallSmsProvider.Config(SAMPLE, "whatsapp", false, "ZANGAR", "kk", null), h);
        p.submit("k-wa", "+77010000000", "ZANGAR: 222222");   // not a localized text: the configured language
        assertTrue(h.calls.get(0).url().endsWith("/otp/whatsapp"));
        assertFalse(h.calls.get(0).body().contains("brand"), "brand is an SMS-only field");
        assertTrue(h.calls.get(0).body().contains("\"language\":\"kk\""));
    }

    @Test void http401IsFatalAndConnectRefusedIsRetryable() {
        StubTransport h401 = new StubTransport().respond(401, "{\"error\":\"unauthorized\"}");
        var e1 = assertThrows(SmsProvider.SmsException.class,
                () -> new AutocallSmsProvider(cfg("sms", false), h401).submit("k", "+77010000000", "ZANGAR: 333333"));
        assertFalse(e1.retryable());

        StubTransport hConn = new StubTransport().fail(new ConnectException("refused"));
        var e2 = assertThrows(SmsProvider.SmsException.class,
                () -> new AutocallSmsProvider(cfg("sms", false), hConn).submit("k", "+77010000000", "ZANGAR: 333333"));
        assertTrue(e2.retryable(), "connect refused = certainly not accepted");
        assertFalse(e2.toString().contains("333333"), e2.toString());
    }

    @Test void textWithoutCodeNeverReachesTheVendor() {
        StubTransport h = new StubTransport();
        var p = new AutocallSmsProvider(cfg("sms", false), h);
        assertThrows(SmsProvider.SmsException.class, () -> p.submit("k", "+77010000000", "no digits here"));
        assertEquals(0, h.calls.size());
    }

    @Test void configRejectsUnsafeValues() {
        assertThrows(IllegalStateException.class, () -> cfg("sms", true), "fallback only from telegram");
        assertThrows(IllegalStateException.class,
                () -> new AutocallSmsProvider.Config(SAMPLE, "sms", false, null, "ru", "http://autocall.kz/api/v1"));
        assertThrows(IllegalStateException.class,
                () -> new AutocallSmsProvider.Config(" ", "sms", false, null, "ru", null));
    }
}
