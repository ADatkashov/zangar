package com.zangar.homeservices.notifications.infrastructure;

import com.google.api.client.json.gson.GsonFactory;
import com.zangar.homeservices.notifications.domain.PushContent;
import com.zangar.homeservices.notifications.domain.PushMessages;
import java.io.IOException;
import java.time.Instant;
import java.util.Map;
import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

/** The wire form of one push: the Android block is unchanged and iOS tokens get the matching APNs block. */
class FcmMessagePlatformTest {
    private static String json(String eventId) throws IOException {
        var content = new PushContent("title", "body", "zangar_orders", true);
        var message = PushMessages.of("token", content, Map.of("app", "client", "eventId", eventId),
                Instant.ofEpochSecond(1_000_000));
        return GsonFactory.getDefaultInstance().toString(message);
    }

    @Test
    void carriesAndroidAndApnsSettings() throws IOException {
        String json = json("42");
        assertTrue(json.contains("\"restricted_package_name\":\"kz.zangar.zangar_client\""), json);
        assertTrue(json.contains("\"channel_id\":\"zangar_orders\""), json);
        assertTrue(json.contains("\"ttl\":\"600s\""), json);
        assertTrue(json.contains("\"apns-expiration\":\"1000600\""), json);
        assertTrue(json.contains("\"apns-collapse-id\":\"42\""), json);
        assertTrue(json.contains("\"sound\":\"default\""), json);
    }

    @Test
    void longEventIdsFitTheApnsCollapseIdLimit() {
        String id = "decision:123e4567-e89b-12d3-a456-426614174000:1798000000.000000";
        String longer = id + "-suffix";
        assertEquals(id, PushMessages.apnsCollapseId(id));
        assertEquals(64, PushMessages.apnsCollapseId(longer).length());
        assertEquals(PushMessages.apnsCollapseId(longer), PushMessages.apnsCollapseId(longer));
    }
}
