package com.zangar.beauty.notifications.infrastructure;

import com.google.auth.oauth2.GoogleCredentials;
import com.google.auth.oauth2.ServiceAccountCredentials;
import com.google.firebase.FirebaseApp;
import com.google.firebase.FirebaseOptions;
import com.google.firebase.messaging.*;
import com.zangar.beauty.notifications.domain.PushProvider;
import jakarta.annotation.PreDestroy;
import java.io.ByteArrayInputStream;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.Base64;
import java.util.Map;
import java.util.function.Function;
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

    private FirebaseApp app;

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
            var options = FirebaseOptions.builder()
                    .setCredentials(credentials())
                    .setConnectTimeout(4000).setReadTimeout(8000).build();
            app = FirebaseApp.initializeApp(options, "zangar-beauty");
        }
        return FirebaseMessaging.getInstance(app);
    }

    @PreDestroy
    synchronized void close() {
        if (app != null) app.delete();
    }

    static String localizedBody(String locale, String action, String app) {
        String[] text = switch (action) {
            case "create" -> new String[]{"Новая запись", "Жаңа жазылым", "New appointment"};
            case "confirm" -> new String[]{"Запись подтверждена", "Жазылым расталды", "Appointment confirmed"};
            case "decline" -> new String[]{"Запись отклонена", "Жазылым қабылданбады", "Appointment declined"};
            case "assign" -> new String[]{"Назначен мастер", "Шебер тағайындалды", "Specialist assigned"};
            case "reschedule" -> new String[]{"Время записи изменено", "Жазылым уақыты өзгерді", "Appointment rescheduled"};
            case "cancel" -> new String[]{"Запись отменена", "Жазылым тоқтатылды", "Appointment cancelled"};
            case "start" -> new String[]{"Визит начался", "Қабылдау басталды", "Visit started"};
            case "complete" -> "client".equals(app)
                    ? new String[]{"Визит завершён. Оставьте отзыв", "Қабылдау аяқталды. Пікір қалдырыңыз", "Visit completed. Leave a review"}
                    : new String[]{"Визит завершён", "Қабылдау аяқталды", "Visit completed"};
            case "no_show" -> new String[]{"Клиент не пришёл", "Клиент келмеді", "Client did not show up"};
            case "price_propose" -> new String[]{"Подтвердите итоговую сумму", "Қорытынды соманы растаңыз", "Confirm the final amount"};
            case "price_accept" -> new String[]{"Клиент подтвердил сумму", "Клиент соманы растады", "Client confirmed the amount"};
            case "price_decline" -> new String[]{"Клиент не согласен с суммой", "Клиент сомамен келіспеді", "Client declined the amount"};
            case "reminder" -> new String[]{"Скоро ваша запись", "Жазылымыңызға аз қалды", "Your appointment is coming up"};
            case "work_due" -> new String[]{"Скоро визит клиента", "Клиент қабылдауы жақын", "Upcoming client visit"};
            default -> new String[]{"Новое уведомление", "Жаңа хабарлама", "New notification"};
        };
        return text[switch (locale) { case "kk" -> 1; case "en" -> 2; default -> 0; }];
    }

    @Override
    public Result send(String token, String locale, Map<String,String> data) {
        String body = localizedBody(locale, data.get("action"), data.get("app"));
        try {
            var android = AndroidConfig.builder().setTtl(600_000)
                    .setRestrictedPackageName("kz.zangar.zangar_" + data.get("app"))
                    .setNotification(AndroidNotification.builder().setTag(data.get("eventId")).setChannelId(CHANNEL_ID).build()).build();
            messaging().send(Message.builder().setToken(token).putAllData(data)
                    .setNotification(Notification.builder().setTitle("ZANGAR").setBody(body).build())
                    .setAndroidConfig(android).build());
            return Result.SENT; // FCM accepted, not proof of device delivery
        } catch (FirebaseMessagingException e) {
            var code = e.getMessagingErrorCode();
            if (code == MessagingErrorCode.UNREGISTERED) return Result.INVALID;
            // INVALID_ARGUMENT can indicate payload defects. Never delete a token on that basis.
            if (code == MessagingErrorCode.INVALID_ARGUMENT || code == MessagingErrorCode.SENDER_ID_MISMATCH)
                return Result.FAILED;
            return Result.RETRY;
        } catch (IOException | RuntimeException e) {
            return Result.RETRY; // Never log SDK errors containing payload, credentials or token.
        }
    }
}
