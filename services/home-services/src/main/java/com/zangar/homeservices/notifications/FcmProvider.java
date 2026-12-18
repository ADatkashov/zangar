package com.zangar.homeservices.notifications;

import com.google.auth.oauth2.GoogleCredentials;
import com.google.firebase.FirebaseApp;
import com.google.firebase.FirebaseOptions;
import com.google.firebase.messaging.*;
import jakarta.annotation.PreDestroy;
import java.io.IOException;
import java.util.Map;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

@Component
@ConditionalOnProperty(name = "notifications.push.enabled", havingValue = "true")
final class FcmProvider implements PushProvider {
    private FirebaseApp app;

    private synchronized FirebaseMessaging messaging() throws IOException {
        if (app == null) {
            var options = FirebaseOptions.builder()
                    .setCredentials(GoogleCredentials.getApplicationDefault())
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
            case "review" -> new String[]{"Новый отзыв", "Жаңа пікір", "New review"};
            case "dispute_opened" -> new String[]{"Открыт спор", "Дау ашылды", "Dispute opened"};
            case "application_submitted" -> new String[]{"Новая заявка компании", "Компаниядан жаңа өтініш", "New company application"};
            case "support_message","dispute_message" -> new String[]{"Новое сообщение", "Жаңа хабарлама", "New message"};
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
                    .setNotification(AndroidNotification.builder().setTag(data.get("eventId")).build()).build();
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

