package kz.zangar.identity.otp;

import static org.junit.jupiter.api.Assertions.*;
import java.net.ConnectException;
import org.junit.jupiter.api.Test;

class MobizonSmsProviderTest extends SmsProviderContract {
    private static final String KEY = "0123456789abcdef0123456789abcdef01234567";

    @Override SmsProvider provider() {
        // Contract shape: Mobizon answers {"code":0,...}; queue one successful answer per contract submit.
        StubTransport h = new StubTransport()
                .respond(200, "{\"code\":0,\"data\":{\"messageId\":\"m-contract\"}}")
                .respond(200, "{\"code\":0,\"data\":{\"messageId\":\"m-contract\"}}")
                .respond(200, "{\"code\":0,\"data\":{\"messageId\":\"m-contract\"}}");
        return new MobizonSmsProvider(new MobizonSmsProvider.Config(KEY, null, null), h);
    }

    @Test void sendShapeRecipientWithoutPlusKeyInBodyNeverUrl() throws Exception {
        StubTransport h = new StubTransport().respond(200, "{\"code\":0,\"data\":{\"messageId\":\"m-9\"},\"message\":\"\"}");
        var p = new MobizonSmsProvider(new MobizonSmsProvider.Config(KEY, "ZANGAR", null), h);
        assertEquals("m-9", p.submit("k-mob", "+77010000000", "ZANGAR: 123456. Do not share this code."));
        var c = h.calls.get(0);
        assertEquals("https://api.mobizon.kz/service/message/sendsmsmessage", c.url());
        assertFalse(c.url().contains(KEY), "the API key must never travel in a URL");
        assertTrue(c.body().contains("recipient=77010000000"), c.body());
        assertTrue(c.body().contains("from=ZANGAR"), c.body());
        assertTrue(c.body().contains("apiKey=" + KEY), "key is a POST parameter, per vendor docs");
        assertTrue(c.body().contains("123456"), "sms text carries the code, like any sms provider");
    }

    @Test void resultCode100QueuedIsAcceptedAndErrorsAreFatalWithoutLeaks() throws Exception {
        StubTransport h100 = new StubTransport().respond(200, "{\"code\":100,\"data\":{}}");
        assertNotNull(new MobizonSmsProvider(new MobizonSmsProvider.Config(KEY, null, null), h100)
                .submit("k", "+77010000000", "ZANGAR: 123456"));

        StubTransport hErr = new StubTransport().respond(200, "{\"code\":123,\"message\":\"bad recipient +77010000000 code 123456\"}");
        var e = assertThrows(SmsProvider.SmsException.class,
                () -> new MobizonSmsProvider(new MobizonSmsProvider.Config(KEY, null, null), hErr)
                        .submit("k", "+77010000000", "ZANGAR: 123456"));
        assertFalse(e.retryable());
        assertFalse(e.toString().contains("77010000000") || e.toString().contains("123456"), e.toString());
        assertFalse(e.toString().contains(KEY), e.toString());
    }

    @Test void connectRefusedIsRetryableHttpErrorIsNot() {
        StubTransport hConn = new StubTransport().fail(new ConnectException("refused"));
        var e1 = assertThrows(SmsProvider.SmsException.class,
                () -> new MobizonSmsProvider(new MobizonSmsProvider.Config(KEY, null, null), hConn)
                        .submit("k", "+77010000000", "ZANGAR: 123456"));
        assertTrue(e1.retryable());

        StubTransport h500 = new StubTransport().respond(500, "boom");
        var e2 = assertThrows(SmsProvider.SmsException.class,
                () -> new MobizonSmsProvider(new MobizonSmsProvider.Config(KEY, null, null), h500)
                        .submit("k", "+77010000000", "ZANGAR: 123456"));
        assertFalse(e2.retryable(), "any HTTP response is ambiguous: the vendor may have accepted");
    }

    @Test void configRequiresKeyAndHttps() {
        assertThrows(IllegalStateException.class, () -> new MobizonSmsProvider.Config(" ", null, null));
        assertThrows(IllegalStateException.class, () -> new MobizonSmsProvider.Config(KEY, null, "http://api.mobizon.kz/x"));
    }
}
