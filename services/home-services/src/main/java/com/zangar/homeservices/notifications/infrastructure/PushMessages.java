package com.zangar.homeservices.notifications.infrastructure;

import com.google.firebase.messaging.*;
import com.zangar.homeservices.notifications.domain.PushContent;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.time.Instant;
import java.util.HexFormat;
import java.util.Map;

/** The FCM message of one push event: the Android block for Android tokens, the APNs block for iOS tokens. */
public final class PushMessages {
    private PushMessages() {}

    private static final long TTL_MILLIS = 600_000;
    /** APNs rejects a longer apns-collapse-id. */
    private static final int APNS_COLLAPSE_ID_MAX_BYTES = 64;

    /** The event id when APNs accepts it as is, otherwise its stable SHA-256 (64 hex characters). */
    public static String apnsCollapseId(String eventId) {
        byte[] bytes = eventId.getBytes(StandardCharsets.UTF_8);
        if (bytes.length <= APNS_COLLAPSE_ID_MAX_BYTES) return eventId;
        try {
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(bytes));
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
    }

    /** One message for both platforms: FCM applies the Android block to Android tokens and the APNs block to iOS tokens. */
    public static Message of(String token, PushContent content, Map<String,String> data, Instant now) {
        // Channel per category; an app build that predates the channel falls back to its default channel.
        // collapseKey + tag = eventId: a re-send of the same event replaces, never duplicates.
        var android = AndroidConfig.builder().setTtl(TTL_MILLIS)
                .setPriority(content.high() ? AndroidConfig.Priority.HIGH : AndroidConfig.Priority.NORMAL)
                .setCollapseKey(data.get("eventId"))
                .setRestrictedPackageName("kz.zangar.zangar_" + data.get("app"))
                .setNotification(AndroidNotification.builder().setTag(data.get("eventId"))
                        .setChannelId(content.category() == null ? FcmProvider.CHANNEL_ID : content.category()).build()).build();
        // The same lifetime and replacement rule on iOS; APNs takes the expiry as an absolute epoch second.
        var apns = ApnsConfig.builder()
                .putHeader("apns-expiration", Long.toString(now.plusMillis(TTL_MILLIS).getEpochSecond()))
                .putHeader("apns-priority", content.high() ? "10" : "5")
                .setAps(Aps.builder().setSound("default").build());
        String eventId = data.get("eventId");
        if (eventId != null) apns.putHeader("apns-collapse-id", apnsCollapseId(eventId));
        return Message.builder().setToken(token).putAllData(data)
                .setNotification(Notification.builder().setTitle(content.title()).setBody(content.body()).build())
                .setAndroidConfig(android).setApnsConfig(apns.build()).build();
    }
}
