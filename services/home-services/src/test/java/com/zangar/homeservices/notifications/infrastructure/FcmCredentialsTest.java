package com.zangar.homeservices.notifications.infrastructure;

import java.nio.charset.StandardCharsets;
import java.util.Base64;
import java.util.Map;
import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;

/** The Render-provisioned service account may arrive as raw JSON or base64; selection must be exact. */
class FcmCredentialsTest {

    private static final String JSON = "{\"type\":\"service_account\"}";

    @Test
    void rawJsonPassesThrough() {
        assertArrayEquals(JSON.getBytes(StandardCharsets.UTF_8), FcmProvider.decodeServiceAccountJson(JSON));
        assertArrayEquals(JSON.getBytes(StandardCharsets.UTF_8), FcmProvider.decodeServiceAccountJson("  " + JSON + "\n"));
    }

    @Test
    void base64AndUrlBase64Decode() {
        byte[] raw = JSON.getBytes(StandardCharsets.UTF_8);
        assertArrayEquals(raw, FcmProvider.decodeServiceAccountJson(Base64.getEncoder().encodeToString(raw)));
        assertArrayEquals(raw, FcmProvider.decodeServiceAccountJson(Base64.getUrlEncoder().encodeToString(raw)));
    }

    @Test
    void blankOrGarbageIsAbsent() {
        assertNull(FcmProvider.decodeServiceAccountJson(null));
        assertNull(FcmProvider.decodeServiceAccountJson(" "));
        assertNull(FcmProvider.decodeServiceAccountJson("!!!not-base64!!!"));
    }

    @Test
    void firstProvisionedEnvWins() {
        Map<String, String> env = Map.of(
                "GOOGLE_APPLICATION_CREDENTIALS_JSON", Base64.getEncoder().encodeToString(JSON.getBytes(StandardCharsets.UTF_8)),
                "FIREBASE_CREDENTIALS_JSON", "{}");
        assertEquals(JSON, new String(FcmProvider.serviceAccountJson(env::get), StandardCharsets.UTF_8));
        assertNull(FcmProvider.serviceAccountJson(name -> null));
    }
}
