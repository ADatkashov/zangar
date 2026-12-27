package com.zangar.homeservices.payments.domain;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.HexFormat;
import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;

/**
 * Verifies signed provider webhooks: header {@code X-Zangar-Signature: t=<unixSeconds>,v1=<hex>} where
 * {@code v1 = HMAC-SHA256(secret, t + "." + rawBody)}. The signed payload includes a timestamp so a
 * captured callback cannot be replayed outside a short window; comparison is constant-time. This is
 * the normalized scheme every real PSP adapter maps its own signing onto (see PAYMENTS.md).
 */
public final class PaymentWebhookSignature {

    static final long TOLERANCE_SECONDS = 300;

    private PaymentWebhookSignature() {}

    public static boolean verify(String secret, String header, String rawBody, long nowSeconds) {
        if (secret == null || secret.isBlank() || header == null || rawBody == null) return false;
        String timestamp = null;
        String signature = null;
        for (String part : header.split(",")) {
            String kv = part.strip();
            if (kv.startsWith("t=")) timestamp = kv.substring(2);
            else if (kv.startsWith("v1=")) signature = kv.substring(3);
        }
        if (timestamp == null || signature == null) return false;
        final long t;
        try {
            t = Long.parseLong(timestamp);
        } catch (NumberFormatException e) {
            return false;
        }
        if (Math.abs(nowSeconds - t) > TOLERANCE_SECONDS) return false;
        final String expected;
        try {
            Mac mac = Mac.getInstance("HmacSHA256");
            mac.init(new SecretKeySpec(secret.getBytes(StandardCharsets.UTF_8), "HmacSHA256"));
            byte[] digest = mac.doFinal((timestamp + "." + rawBody).getBytes(StandardCharsets.UTF_8));
            expected = HexFormat.of().formatHex(digest);
        } catch (Exception e) {
            return false;
        }
        return MessageDigest.isEqual(
                expected.getBytes(StandardCharsets.UTF_8), signature.getBytes(StandardCharsets.UTF_8));
    }
}
