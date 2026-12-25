package com.zangar.homeservices.payments.domain;

import java.nio.charset.StandardCharsets;
import java.util.HexFormat;
import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import org.junit.jupiter.api.Test;
import static org.assertj.core.api.Assertions.assertThat;

/** Pure unit checks for the webhook HMAC scheme (no Spring context needed). */
class PaymentWebhookSignatureTest {

    private static String header(String secret, long t, String rawBody) throws Exception {
        Mac mac = Mac.getInstance("HmacSHA256");
        mac.init(new SecretKeySpec(secret.getBytes(StandardCharsets.UTF_8), "HmacSHA256"));
        String v1 = HexFormat.of().formatHex(mac.doFinal((t + "." + rawBody).getBytes(StandardCharsets.UTF_8)));
        return "t=" + t + ",v1=" + v1;
    }

    @Test void validSignaturePassesWithinTolerance() throws Exception {
        long now = 1_800_000_000L;
        String raw = "{\"eventId\":\"evt-1\"}";
        assertThat(PaymentWebhookSignature.verify("secret", header("secret", now, raw), raw, now)).isTrue();
    }

    @Test void tamperedBodyAndStaleTimestampFail() throws Exception {
        long now = 1_800_000_000L;
        String raw = "{\"eventId\":\"evt-1\"}";
        String good = header("secret", now, raw);
        assertThat(PaymentWebhookSignature.verify("secret", good, raw + " ", now)).isFalse();
        assertThat(PaymentWebhookSignature.verify("secret", header("secret", now - 301, raw), raw, now)).isFalse();
        assertThat(PaymentWebhookSignature.verify("secret", header("other", now, raw), raw, now)).isFalse();
        assertThat(PaymentWebhookSignature.verify("", good, raw, now)).isFalse();
        assertThat(PaymentWebhookSignature.verify("secret", "garbage", raw, now)).isFalse();
        assertThat(PaymentWebhookSignature.verify("secret", null, raw, now)).isFalse();
    }
}
