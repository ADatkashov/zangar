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
import java.util.Base64;
import java.util.Map;
import java.util.function.Function;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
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
            var options = FirebaseOptions.builder()
                    .setCredentials(credentials())
                    .setConnectTimeout(4000).setReadTimeout(8000).build();
            app = FirebaseApp.initializeApp(options, "zangar-home");
        }
        return FirebaseMessaging.getInstance(app);
    }

    @PreDestroy
    synchronized void close() {
        if (app != null) app.delete();
    }

    static String localizedBody(String locale, String action, String app) {
        String[] text = switch (action) {
            case "create" -> new String[]{"Новый заказ", "Жаңа тапсырыс", "New order"};
            case "decision_due" -> new String[]{"Скоро истечёт срок принятия заказа", "Тапсырысты қабылдау уақыты аяқталуға жақын", "Order response deadline approaching"};
            case "work_due" -> new String[]{"Скоро начало работы", "Жұмыс жақында басталады", "Upcoming job"};
            case "confirm", "accept" -> new String[]{"Заказ принят", "Тапсырыс қабылданды", "Order accepted"};
            case "assign" -> new String[]{"Назначен специалист", "Маман тағайындалды", "Specialist assigned"};
            case "depart" -> new String[]{"Специалист выехал", "Маман жолға шықты", "Specialist on the way"};
            case "arrive" -> new String[]{"Специалист прибыл", "Маман келді", "Specialist arrived"};
            case "start" -> new String[]{"Работа началась", "Жұмыс басталды", "Work started"};
            case "complete" -> "client".equals(app)
                    ? new String[]{"Работа завершена. Оставьте отзыв", "Жұмыс аяқталды. Пікір қалдырыңыз", "Work completed. Leave a review"}
                    : new String[]{"Работа завершена", "Жұмыс аяқталды", "Work completed"};
            case "auto_decline" -> new String[]{"Заказ отклонён", "Тапсырыс қабылданбады", "Order declined"};
            case "cancel" -> new String[]{"Заказ отменён", "Тапсырыс тоқтатылды", "Order cancelled"};
            case "reschedule" -> new String[]{"Время заказа изменено", "Тапсырыс уақыты өзгерді", "Order rescheduled"};
            case "estimate_proposed" -> new String[]{"Смета ожидает согласования", "Смета мақұлдауды күтуде", "Estimate awaiting approval"};
            case "estimate_approved" -> new String[]{"Смета согласована", "Смета мақұлданды", "Estimate approved"};
            case "estimate_rejected" -> new String[]{"Смета отклонена", "Смета қабылданбады", "Estimate declined"};
            case "decline" -> new String[]{"Заказ отклонён", "Тапсырыс қабылданбады", "Order declined"};
            case "completion_confirmed" -> new String[]{"Клиент подтвердил выполнение", "Клиент орындалуды растады", "Completion confirmed"};
            case "problem_reported" -> new String[]{"Сообщено о проблеме по заказу", "Тапсырыс бойынша мәселе хабарланды", "Problem reported on an order"};
            case "reschedule_requested" -> new String[]{"Запрос на перенос времени", "Уақытты ауыстыру сұрауы", "Reschedule requested"};
            case "dispute_resolved" -> new String[]{"Спор решён", "Дау шешілді", "Dispute resolved"};
            case "dispute_rejected" -> new String[]{"Спор отклонён", "Дау қабылданбады", "Dispute rejected"};
            case "review" -> new String[]{"Новый отзыв", "Жаңа пікір", "New review"};
            case "dispute_opened" -> new String[]{"Открыт спор", "Дау ашылды", "Dispute opened"};
            case "application_submitted" -> new String[]{"Новая заявка компании", "Компаниядан жаңа өтініш", "New company application"};
            case "support_message","dispute_message" -> new String[]{"Новое сообщение", "Жаңа хабарлама", "New message"};
            default -> new String[]{"Новое уведомление", "Жаңа хабарландыру", "New notification"};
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
            // Diagnostics only: error code and HTTP status. Never the message, token, payload or credentials.
            log.warn("FCM send rejected: code={} errorCode={} httpStatus={} cause={} app={} action={}", code,
                    e.getErrorCode(),
                    e.getHttpResponse() == null ? null : e.getHttpResponse().getStatusCode(),
                    e.getCause() == null ? null : e.getCause().getClass().getName(),
                    data.get("app"), data.get("action"));
            // DEV evidence: devices receive the push, yet the SDK throws with a ZipException cause (code, HTTP status
            // and message all empty) while decoding FCM's response. The request was sent and delivered, so retrying
            // only re-sends the same notification up to 7 times. Treat that exact case as accepted, not retryable.
            if (code == null && hasCause(e, java.util.zip.ZipException.class)) {
                log.warn("FCM response undecodable (ZipException) after send; treating as accepted. frames={} app={} action={}",
                        topFrames(e, 6), data.get("app"), data.get("action"));
                return Result.SENT;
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
