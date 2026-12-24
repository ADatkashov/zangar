package com.zangar.homeservices.notifications;

import com.google.auth.oauth2.GoogleCredentials;
import com.google.auth.oauth2.ServiceAccountCredentials;
import com.google.firebase.FirebaseApp;
import com.google.firebase.FirebaseOptions;
import com.google.firebase.messaging.*;
import jakarta.annotation.PreDestroy;
import java.io.ByteArrayInputStream;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.time.Instant;
import java.util.Base64;
import java.util.HexFormat;
import java.util.Map;
import java.util.function.Function;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

@Component
@ConditionalOnProperty(name = "notifications.push.enabled", havingValue = "true")
final class FcmProvider implements PushProvider {
    /** Android channel the apps create at startup; the server must target the same id. */
    static final String CHANNEL_ID = "zangar_main";

    private static final String[] SERVICE_ACCOUNT_ENV = {
        "FIREBASE_SERVICE_ACCOUNT_JSON", "GOOGLE_APPLICATION_CREDENTIALS_JSON", "FIREBASE_CREDENTIALS_JSON"
    };

    private static final Logger log = LoggerFactory.getLogger(FcmProvider.class);

    private FirebaseApp app;

    /**
     * Diagnostic switch for the FCM response-decoding problem: when true, the request omits Accept-Encoding so the
     * reply is not gzip-compressed. Default false (wire behaviour unchanged).
     */
    @Value("${notifications.push.fcm.identity-encoding:false}")
    private boolean identityEncoding;

    /** Decodes a service-account JSON supplied raw or base64-encoded. Never logs the value. */
    static byte[] decodeServiceAccountJson(String raw) {
        if (raw == null) return null;
        String value = raw.trim();
        if (value.isEmpty()) return null;
        if (value.startsWith("{")) return value.getBytes(StandardCharsets.UTF_8);
        try { return Base64.getDecoder().decode(value); } catch (IllegalArgumentException ignored) { }
        try { return Base64.getMimeDecoder().decode(value); } catch (IllegalArgumentException ignored) { }
        try { return Base64.getUrlDecoder().decode(value); } catch (IllegalArgumentException ignored) { }
        return null;
    }

    static byte[] serviceAccountJson(Function<String, String> env) {
        for (String name : SERVICE_ACCOUNT_ENV) {
            byte[] decoded = decodeServiceAccountJson(env.apply(name));
            if (decoded != null && decoded.length > 0) return decoded;
        }
        return null;
    }

    static boolean hasCause(Throwable t, Class<? extends Throwable> type) {
        for (int i = 0; t != null && i < 10; i++, t = t.getCause()) if (type.isInstance(t)) return true;
        return false;
    }

    /**
     * The SDK could not decode FCM's response (ZipException, no messaging error code). Only a recorded 2xx status
     * proves FCM accepted the message; anything else is classified by the real HTTP status, never assumed accepted.
     */
    static Result classifyUndecodableResponse(Integer httpStatus) {
        if (httpStatus == null) return Result.RETRY; // no response was read: nothing was accepted
        if (httpStatus >= 200 && httpStatus < 300) return Result.SENT;
        if (httpStatus == 408 || httpStatus == 429 || httpStatus >= 500) return Result.RETRY;
        return Result.FAILED; // 3xx/4xx: credentials, quota or payload problem; retrying will not help
    }

    /** Class.method of the deepest cause's first frames: no messages, no values. */
    static String topFrames(Throwable t, int max) {
        Throwable root = t;
        for (int i = 0; root.getCause() != null && i < 10; i++) root = root.getCause();
        var sb = new StringBuilder(root.getClass().getName());
        StackTraceElement[] st = root.getStackTrace();
        for (int i = 0; i < Math.min(max, st.length); i++) {
            sb.append(" <- ").append(st[i].getClassName()).append('.').append(st[i].getMethodName());
        }
        return sb.toString();
    }

    static java.util.List<String> credentialEnvNamesSet() {
        var set = new java.util.ArrayList<String>();
        for (String name : SERVICE_ACCOUNT_ENV) if (decodeServiceAccountJson(System.getenv(name)) != null) set.add(name);
        String adc = System.getenv("GOOGLE_APPLICATION_CREDENTIALS");
        if (adc != null && !adc.isBlank()) {
            set.add(adc.trim().startsWith("{") ? "GOOGLE_APPLICATION_CREDENTIALS(inline-json)"
                    : java.nio.file.Files.isReadable(java.nio.file.Path.of(adc.trim()))
                        ? "GOOGLE_APPLICATION_CREDENTIALS(readable-file)" : "GOOGLE_APPLICATION_CREDENTIALS(unreadable-path)");
        }
        return set;
    }

    private GoogleCredentials credentials() throws IOException {
        byte[] json = serviceAccountJson(System::getenv);
        if (json == null) return GoogleCredentials.getApplicationDefault();
        GoogleCredentials credentials = GoogleCredentials.fromStream(new ByteArrayInputStream(json));
        if (credentials instanceof ServiceAccountCredentials) {
            credentials = credentials.createScoped("https://www.googleapis.com/auth/firebase.messaging");
        }
        return credentials;
    }

    private synchronized FirebaseMessaging messaging() throws IOException {
        if (app == null) {
            var builder = FirebaseOptions.builder()
                    .setCredentials(credentials())
                    .setConnectTimeout(4000).setReadTimeout(8000);
            try {
                builder.setHttpTransport(new FcmHttpTransport(identityEncoding));
            } catch (IllegalStateException e) {
                log.warn("FCM response recording unavailable, using the SDK default transport: {}", e.getMessage());
            }
            app = FirebaseApp.initializeApp(builder.build(), "zangar-home");
        }
        return FirebaseMessaging.getInstance(app);
    }

    @PreDestroy
    synchronized void close() {
        if (app != null) app.delete();
    }

    private static final long TTL_MILLIS = 600_000;
    /** APNs rejects a longer apns-collapse-id. */
    private static final int APNS_COLLAPSE_ID_MAX_BYTES = 64;

    /** The event id when APNs accepts it as is, otherwise its stable SHA-256 (64 hex characters). */
    static String apnsCollapseId(String eventId) {
        byte[] bytes = eventId.getBytes(StandardCharsets.UTF_8);
        if (bytes.length <= APNS_COLLAPSE_ID_MAX_BYTES) return eventId;
        try {
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(bytes));
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
    }

    /** One message for both platforms: FCM applies the Android block to Android tokens and the APNs block to iOS tokens. */
    static Message message(String token, PushContent content, Map<String,String> data, Instant now) {
        // Channel per category; an app build that predates the channel falls back to its default channel.
        // collapseKey + tag = eventId: a re-send of the same event replaces, never duplicates.
        var android = AndroidConfig.builder().setTtl(TTL_MILLIS)
                .setPriority(content.high() ? AndroidConfig.Priority.HIGH : AndroidConfig.Priority.NORMAL)
                .setCollapseKey(data.get("eventId"))
                .setRestrictedPackageName("kz.zangar.zangar_" + data.get("app"))
                .setNotification(AndroidNotification.builder().setTag(data.get("eventId"))
                        .setChannelId(content.category() == null ? CHANNEL_ID : content.category()).build()).build();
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

    @Override
    public Result send(String token, PushContent content, Map<String,String> data) {
        FcmHttpTransport.reset();
        try {
            messaging().send(message(token, content, data, Instant.now()));
            return Result.SENT; // FCM accepted, not proof of device delivery
        } catch (FirebaseMessagingException e) {
            var code = e.getMessagingErrorCode();
            // Diagnostics only: error code and HTTP status. Never the message, token, payload or credentials.
            log.warn("FCM send rejected: code={} errorCode={} httpStatus={} cause={} app={} action={}", code,
                    e.getErrorCode(),
                    e.getHttpResponse() == null ? null : e.getHttpResponse().getStatusCode(),
                    e.getCause() == null ? null : e.getCause().getClass().getName(),
                    data.get("app"), data.get("action"));
            // The SDK threw while decoding a response that carried no usable messaging error code (DEV: ZipException
            // from a gzip-labelled body). Decide by the HTTP status the transport actually saw. 2xx = FCM accepted the
            // message (not proof of device delivery); a 5xx/429 is retried; other statuses fail without retry.
            if (code == null && hasCause(e, java.util.zip.ZipException.class)) {
                var seen = FcmHttpTransport.last();
                var result = classifyUndecodableResponse(seen == null ? null : seen.status());
                log.warn("FCM response undecodable (ZipException): result={} httpStatus={} contentEncoding={} contentLength={} frames={} app={} action={}",
                        result, seen == null ? null : seen.status(), seen == null ? null : seen.contentEncoding(),
                        seen == null ? null : seen.contentLength(), topFrames(e, 6), data.get("app"), data.get("action"));
                return result;
            }
            if (code == MessagingErrorCode.UNREGISTERED) return Result.INVALID;
            // INVALID_ARGUMENT can indicate payload defects. Never delete a token on that basis.
            if (code == MessagingErrorCode.INVALID_ARGUMENT || code == MessagingErrorCode.SENDER_ID_MISMATCH)
                return Result.FAILED;
            return Result.RETRY;
        } catch (IOException | RuntimeException e) {
            // Exception class and the names (never values) of credential variables that are set.
            log.warn("FCM send failed: exception={} cause={} credentialEnvSet={} app={} action={}",
                    e.getClass().getName(), e.getCause() == null ? null : e.getCause().getClass().getName(),
                    credentialEnvNamesSet(), data.get("app"), data.get("action"));
            return Result.RETRY; // Never log SDK errors containing payload, credentials or token.
        }
    }
}
