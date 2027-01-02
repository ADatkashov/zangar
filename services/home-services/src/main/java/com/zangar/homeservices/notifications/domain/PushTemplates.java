package com.zangar.homeservices.notifications.domain;

import com.zangar.homeservices.shared.WireTime;
import java.time.Instant;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.time.ZoneId;
import java.time.format.DateTimeFormatter;
import java.util.HashMap;
import java.util.Map;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * The single place where push texts live (RU/KK/EN), per receiving app and domain event. A template uses
 * placeholders {@code {order} {service} {when} {status}} and optional groups {@code [ ... ]}: a group is dropped when any
 * placeholder inside it has no value, so missing optional data never leaves holes or raw placeholders.
 *
 * <p>Only order number, service title, visit time and a coarse status are ever rendered. Addresses, phones, names, prices,
 * notes and free text are never available to this class (see {@link Facts}). With {@code hideDetails} the notification keeps the
 * app name as title and a one-line neutral body.
 *
 * <p>Domains: {@code home} is defined here. A further service of the Super App (for example Beauty) registers its own
 * catalog under its own domain key and reuses {@link #render} unchanged; delivery infrastructure (devices, outbox, worker, FCM)
 * is already domain-agnostic.
 */
public final class PushTemplates {
    private PushTemplates() {}

    public static final String HOME = "home";
    public static final ZoneId ZONE = WireTime.ZONE;

    /** Android channel ids; the Flutter package creates exactly these. */
    public enum Category {
        ORDERS("zangar_orders"), REMINDERS("zangar_reminders"), SUPPORT("zangar_support");
        public final String channel;
        Category(String channel) { this.channel = channel; }
        /** The category a rendered notification belongs to; anything unknown counts as an order update. */
        public static Category ofChannel(String channel) {
            for (Category c : values()) if (c.channel.equals(channel)) return c;
            return ORDERS;
        }
    }

    /** Everything a template may use. Deliberately has no address, phone, name, price or free-text field. */
    public record Facts(String domain, String app, String action, String locale, String orderNumber, String service,
                        OffsetDateTime slot, String status, boolean hideDetails, Instant now) {}

    private record Tpl(Category category, boolean high, boolean silent, Map<String, String[]> text) {}

    private static final Map<String, Tpl> CATALOG = new HashMap<>();

    /** Read-only description of one registered template for Control (no texts: only what is needed to list and audit the catalog). */
    public record Info(String domain, String app, String action, String category, boolean highPriority, boolean silent, java.util.List<String> locales) {}

    /** Every registered template, sorted by app then action. Texts stay in this class (single source of truth). */
    public static java.util.List<Info> catalog() {
        return CATALOG.entrySet().stream().sorted(Map.Entry.comparingByKey()).map(e -> {
            String[] k = e.getKey().split(":", 3);
            Tpl t = e.getValue();
            return new Info(k[0], k[1], k[2], t.category().name().toLowerCase(java.util.Locale.ROOT), t.high(), t.silent(),
                    t.text().keySet().stream().sorted().toList());
        }).toList();
    }

    private static void reg(String apps, String actions, Category c, boolean high, String ru, String kk, String en) {
        reg(apps, actions, c, high, false, ru, kk, en);
    }

    /** Each text is {@code "Title|Body"}. {@code apps}/{@code actions} are comma lists. */
    private static void reg(String apps, String actions, Category c, boolean high, boolean silent, String ru, String kk, String en) {
        Map<String, String[]> text = Map.of("ru", ru.split("\\|", 2), "kk", kk.split("\\|", 2), "en", en.split("\\|", 2));
        for (String app : apps.split(","))
            for (String action : actions.split(","))
                CATALOG.put(HOME + ":" + app + ":" + action, new Tpl(c, high, silent, text));
    }

    static {
        // ---- Client -------------------------------------------------------------------------------------------------
        reg("client", "confirm", Category.ORDERS, true,
                "Заказ подтверждён|Заказ[ {order}][ «{service}»] подтверждён.[ Визит {when}.]",
                "Тапсырыс расталды|Тапсырыс[ {order}][ «{service}»] расталды.[ Келу уақыты: {when}.]",
                "Order confirmed|Order[ {order}][ «{service}»] is confirmed.[ Visit {when}.]");
        reg("client", "decline", Category.ORDERS, true,
                "Заказ отклонён|Заказ[ {order}][ «{service}»] отклонён. Выберите другое время или исполнителя.",
                "Тапсырыс қабылданбады|Тапсырыс[ {order}][ «{service}»] қабылданбады. Басқа уақыт не орындаушыны таңдаңыз.",
                "Order declined|Order[ {order}][ «{service}»] was declined. Choose another time or provider.");
        reg("client", "auto_decline", Category.ORDERS, true,
                "Заказ не подтверждён вовремя|Заказ[ {order}][ «{service}»] отклонён: исполнитель не ответил вовремя. Выберите другого исполнителя.",
                "Тапсырыс уақытында расталмады|Тапсырыс[ {order}][ «{service}»] қабылданбады: орындаушы уақытында жауап бермеді. Басқа орындаушыны таңдаңыз.",
                "Order not confirmed in time|Order[ {order}][ «{service}»] was declined: the provider did not respond in time. Choose another provider.");
        reg("client", "assign", Category.ORDERS, true,
                "Назначен специалист|По заказу[ {order}][ «{service}»] назначен специалист.[ Визит {when}.]",
                "Маман тағайындалды|Тапсырыс[ {order}][ «{service}»] бойынша маман тағайындалды.[ Келу уақыты: {when}.]",
                "Specialist assigned|A specialist is assigned to order[ {order}][ «{service}»].[ Visit {when}.]");
        reg("client", "accept", Category.ORDERS, false,
                "Специалист принял заказ|Специалист принял заказ[ {order}][ «{service}»].[ Визит {when}.]",
                "Маман тапсырысты қабылдады|Маман тапсырысты[ {order}][ «{service}»] қабылдады.[ Келу уақыты: {when}.]",
                "Specialist accepted the order|The specialist accepted order[ {order}][ «{service}»].[ Visit {when}.]");
        reg("client", "depart", Category.ORDERS, true,
                "Специалист выехал|Специалист направляется к вам по заказу[ {order}][ «{service}»].",
                "Маман жолға шықты|Маман тапсырыс[ {order}][ «{service}»] бойынша сізге бара жатыр.",
                "Specialist is on the way|The specialist is heading to you for order[ {order}][ «{service}»].");
        reg("client", "arrive", Category.ORDERS, true,
                "Специалист прибыл|Специалист прибыл по заказу[ {order}][ «{service}»]. Встречайте.",
                "Маман келді|Маман тапсырыс[ {order}][ «{service}»] бойынша келді. Қарсы алыңыз.",
                "Specialist has arrived|The specialist has arrived for order[ {order}][ «{service}»].");
        reg("client", "start", Category.ORDERS, false,
                "Работа началась|Специалист приступил к работе по заказу[ {order}][ «{service}»].",
                "Жұмыс басталды|Маман тапсырыс[ {order}][ «{service}»] бойынша жұмысты бастады.",
                "Work started|The specialist started work on order[ {order}][ «{service}»].");
        reg("client", "complete", Category.ORDERS, true,
                "Работа завершена|Заказ[ {order}][ «{service}»] выполнен. Подтвердите выполнение и оцените качество услуги.",
                "Жұмыс аяқталды|Тапсырыс[ {order}][ «{service}»] орындалды. Орындалуын растап, қызмет сапасын бағалаңыз.",
                "Work completed|Order[ {order}][ «{service}»] is done. Confirm completion and rate the service.");
        reg("client", "cancel", Category.ORDERS, false,
                "Заказ отменён|Заказ[ {order}][ «{service}»] отменён.",
                "Тапсырыс тоқтатылды|Тапсырыс[ {order}][ «{service}»] тоқтатылды.",
                "Order cancelled|Order[ {order}][ «{service}»] was cancelled.");
        reg("client", "reschedule", Category.ORDERS, true,
                "Время заказа изменено|Время визита по заказу[ {order}] изменено.[ Новое время: {when}.]",
                "Тапсырыс уақыты өзгерді|Тапсырыс[ {order}] бойынша келу уақыты өзгерді.[ Жаңа уақыт: {when}.]",
                "Order time changed|The visit time for order[ {order}] has changed.[ New time: {when}.]");
        reg("client", "estimate_proposed", Category.ORDERS, true,
                "Смета ожидает согласования|Специалист подготовил смету по заказу[ {order}]. Согласуйте или отклоните её.",
                "Смета мақұлдауды күтуде|Маман тапсырыс[ {order}] бойынша смета дайындады. Мақұлдаңыз немесе қабылдамаңыз.",
                "Estimate awaiting approval|The specialist prepared an estimate for order[ {order}]. Approve or decline it.");
        reg("client", "estimate_withdrawn", Category.ORDERS, false,
                "Смета отозвана|Специалист отозвал смету по заказу[ {order}].",
                "Смета қайтарылып алынды|Маман тапсырыс[ {order}] бойынша сметаны қайтарып алды.",
                "Estimate withdrawn|The specialist withdrew the estimate for order[ {order}].");
        reg("client", "photo_requested", Category.ORDERS, false, true,
                "Фото|Фото", "Фото|Фото", "Photo|Photo"); // internal specialist step, never pushed to the customer
        reg("client", "photo_uploaded", Category.ORDERS, false,
                "Добавлены фото|Специалист добавил фото по заказу[ {order}].",
                "Фото қосылды|Маман тапсырыс[ {order}] бойынша фото қосты.",
                "Photos added|The specialist added photos to order[ {order}].");
        reg("client", "dispute_resolved", Category.SUPPORT, true,
                "Спор решён|Обращение по заказу[ {order}] рассмотрено. Решение — в приложении.",
                "Дау шешілді|Тапсырыс[ {order}] бойынша өтініш қаралды. Шешім қолданбада.",
                "Dispute resolved|Your dispute for order[ {order}] has been reviewed. See the decision in the app.");
        reg("client", "dispute_rejected", Category.SUPPORT, true,
                "Обращение отклонено|Обращение по заказу[ {order}] отклонено. Подробности — в приложении.",
                "Өтініш қабылданбады|Тапсырыс[ {order}] бойынша өтініш қабылданбады. Толығырақ қолданбада.",
                "Dispute rejected|Your dispute for order[ {order}] was rejected. Details are in the app.");
        reg("client,pro", "order_message", Category.ORDERS, true,
                "Новое сообщение|Новое сообщение по заказу[ {order}]. Откройте приложение.",
                "Жаңа хабарлама|Тапсырыс[ {order}] бойынша жаңа хабарлама. Қолданбаны ашыңыз.",
                "New message|New message on order[ {order}]. Open the app.");
        reg("client,pro,control", "dispute_message", Category.SUPPORT, true,
                "Новое сообщение по спору|Новое сообщение по обращению[ по заказу {order}]. Ответьте в приложении.",
                "Дау бойынша жаңа хабарлама|Өтініш бойынша[ тапсырыс {order}] жаңа хабарлама келді. Қолданбада жауап беріңіз.",
                "New dispute message|New message on the dispute[ for order {order}]. Reply in the app.");
        reg("client,business,pro,control", "support_message", Category.SUPPORT, true,
                "Ответ поддержки|Служба поддержки написала вам. Откройте приложение.",
                "Қолдау қызметінің жауабы|Қолдау қызметі сізге жазды. Қолданбаны ашыңыз.",
                "Support replied|ZANGAR support wrote to you. Open the app.");
        reg("client", "visit_due", Category.REMINDERS, true,
                "Скоро визит|Скоро визит по заказу[ {order}][ «{service}»].[ Начало: {when}.]",
                "Келу уақыты таяп қалды|Тапсырыс[ {order}][ «{service}»] бойынша келу уақыты таяп қалды.[ Басталуы: {when}.]",
                "Visit coming up|Your visit for order[ {order}][ «{service}»] is coming up.[ Starts {when}.]");

        // ---- Business -----------------------------------------------------------------------------------------------
        reg("business", "create", Category.ORDERS, true,
                "Новый заказ|Поступил заказ[ {order}][ «{service}»].[ Время: {when}.] Подтвердите или отклоните.",
                "Жаңа тапсырыс|Тапсырыс[ {order}][ «{service}»] түсті.[ Уақыты: {when}.] Растаңыз немесе қабылдамаңыз.",
                "New order|New order[ {order}][ «{service}»].[ Time: {when}.] Confirm or decline it.");
        reg("business", "decision_due", Category.REMINDERS, true,
                "Истекает время подтверждения|Ответьте на заказ[ {order}][ «{service}»]: срок решения скоро истечёт.",
                "Растау уақыты таусылып барады|Тапсырысқа[ {order}][ «{service}»] жауап беріңіз: шешім мерзімі жақында аяқталады.",
                "Confirmation time running out|Respond to order[ {order}][ «{service}»]: the decision deadline is near.");
        reg("business", "auto_decline", Category.ORDERS, true,
                "Срок подтверждения истёк|Заказ[ {order}][ «{service}»] отклонён автоматически: ответ не был получен вовремя.",
                "Растау мерзімі өтті|Тапсырыс[ {order}][ «{service}»] автоматты түрде қабылданбады: жауап уақытында келмеді.",
                "Confirmation deadline passed|Order[ {order}][ «{service}»] was declined automatically: no response in time.");
        reg("business", "assign_due", Category.REMINDERS, true,
                "Требуется назначить специалиста|Заказ[ {order}][ «{service}»] подтверждён, специалист не назначен.[ Визит {when}.]",
                "Маманды тағайындау қажет|Тапсырыс[ {order}][ «{service}»] расталды, маман тағайындалмаған.[ Келу уақыты: {when}.]",
                "Assign a specialist|Order[ {order}][ «{service}»] is confirmed but has no specialist.[ Visit {when}.]");
        reg("business", "cancel", Category.ORDERS, true,
                "Заказ отменён|Клиент отменил заказ[ {order}][ «{service}»].",
                "Тапсырыс тоқтатылды|Клиент тапсырысты[ {order}][ «{service}»] тоқтатты.",
                "Order cancelled|The customer cancelled order[ {order}][ «{service}»].");
        reg("business", "reschedule", Category.ORDERS, true,
                "Клиент перенёс заказ|Клиент изменил время заказа[ {order}].[ Новое время: {when}.]",
                "Клиент тапсырысты ауыстырды|Клиент тапсырыс[ {order}] уақытын өзгертті.[ Жаңа уақыт: {when}.]",
                "Customer rescheduled|The customer changed the time of order[ {order}].[ New time: {when}.]");
        reg("business", "reschedule_requested", Category.ORDERS, true,
                "Запрос на перенос|Запрошен перенос заказа[ {order}].[ Время: {when}.] Рассмотрите запрос.",
                "Ауыстыру сұрауы|Тапсырыс[ {order}] ауыстыру сұралды.[ Уақыты: {when}.] Сұранысты қарап шығыңыз.",
                "Reschedule requested|A reschedule was requested for order[ {order}].[ Time: {when}.] Review the request.");
        reg("business", "accept", Category.ORDERS, false,
                "Специалист принял заказ|Специалист принял заказ[ {order}][ «{service}»].[ Статус: {status}.]",
                "Маман тапсырысты қабылдады|Маман тапсырысты[ {order}][ «{service}»] қабылдады.[ Күйі: {status}.]",
                "Specialist accepted|The specialist accepted order[ {order}][ «{service}»].[ Status: {status}.]");
        reg("business", "depart", Category.ORDERS, false,
                "Специалист выехал|Специалист выехал по заказу[ {order}][ «{service}»].[ Статус: {status}.]",
                "Маман жолға шықты|Маман тапсырыс[ {order}][ «{service}»] бойынша жолға шықты.[ Күйі: {status}.]",
                "Specialist on the way|The specialist is on the way for order[ {order}][ «{service}»].[ Status: {status}.]");
        reg("business", "arrive", Category.ORDERS, false,
                "Специалист прибыл|Специалист прибыл по заказу[ {order}][ «{service}»].[ Статус: {status}.]",
                "Маман келді|Маман тапсырыс[ {order}][ «{service}»] бойынша келді.[ Күйі: {status}.]",
                "Specialist arrived|The specialist arrived for order[ {order}][ «{service}»].[ Status: {status}.]");
        reg("business", "start", Category.ORDERS, false,
                "Работа началась|Работа по заказу[ {order}][ «{service}»] началась.[ Статус: {status}.]",
                "Жұмыс басталды|Тапсырыс[ {order}][ «{service}»] бойынша жұмыс басталды.[ Күйі: {status}.]",
                "Work started|Work on order[ {order}][ «{service}»] has started.[ Status: {status}.]");
        reg("business", "complete", Category.ORDERS, false,
                "Работа завершена|Специалист завершил заказ[ {order}][ «{service}»]. Ожидается подтверждение клиента.",
                "Жұмыс аяқталды|Маман тапсырысты[ {order}][ «{service}»] аяқтады. Клиенттің растауы күтілуде.",
                "Work completed|The specialist finished order[ {order}][ «{service}»]. Awaiting customer confirmation.");
        reg("business,pro", "estimate_approved", Category.ORDERS, true,
                "Смета согласована|Клиент согласовал смету по заказу[ {order}][ «{service}»].",
                "Смета мақұлданды|Клиент тапсырыс[ {order}][ «{service}»] бойынша сметаны мақұлдады.",
                "Estimate approved|The customer approved the estimate for order[ {order}][ «{service}»].");
        reg("business,pro", "estimate_rejected", Category.ORDERS, true,
                "Смета отклонена|Клиент отклонил смету по заказу[ {order}][ «{service}»].",
                "Смета қабылданбады|Клиент тапсырыс[ {order}][ «{service}»] бойынша сметаны қабылдамады.",
                "Estimate declined|The customer declined the estimate for order[ {order}][ «{service}»].");
        reg("business,pro", "completion_confirmed", Category.ORDERS, false,
                "Клиент подтвердил выполнение|Клиент подтвердил выполнение заказа[ {order}][ «{service}»].",
                "Клиент орындалуын растады|Клиент тапсырыстың[ {order}][ «{service}»] орындалуын растады.",
                "Completion confirmed|The customer confirmed completion of order[ {order}][ «{service}»].");
        reg("business,pro", "review", Category.ORDERS, false,
                "Новый отзыв|Клиент оставил отзыв по заказу[ {order}][ «{service}»].",
                "Жаңа пікір|Клиент тапсырыс[ {order}][ «{service}»] бойынша пікір қалдырды.",
                "New review|The customer left a review for order[ {order}][ «{service}»].");
        reg("business,pro", "problem_reported", Category.ORDERS, true,
                "Сообщено о проблеме|По заказу[ {order}][ «{service}»] сообщено о проблеме. Проверьте детали.",
                "Мәселе хабарланды|Тапсырыс[ {order}][ «{service}»] бойынша мәселе хабарланды. Мәліметтерді тексеріңіз.",
                "Problem reported|A problem was reported for order[ {order}][ «{service}»]. Check the details.");
        reg("business", "payment_claimed", Category.ORDERS, true,
                "Клиент сообщил об оплате|По заказу[ {order}][ «{service}»] клиент сообщил об оплате. Проверьте поступление и подтвердите.",
                "Клиент төлегенін хабарлады|Тапсырыс[ {order}][ «{service}»] бойынша клиент төлегенін хабарлады. Ақшаның түскенін тексеріп, растаңыз.",
                "Customer reported payment|The customer reported paying for order[ {order}][ «{service}»]. Check the money and confirm.");
        reg("client,business", "payment_confirmed", Category.ORDERS, false,
                "Получение оплаты подтверждено|Бизнес подтвердил получение оплаты по заказу[ {order}][ «{service}»].",
                "Төлемнің алынғаны расталды|Бизнес тапсырыс[ {order}][ «{service}»] бойынша төлемді алғанын растады.",
                "Payment receipt confirmed|The business confirmed receiving payment for order[ {order}][ «{service}»].");
        reg("client", "payment_rejected", Category.ORDERS, true,
                "Оплата не подтверждена|Бизнес не подтвердил получение денег по заказу[ {order}][ «{service}»]. Проверьте детали.",
                "Төлем расталмады|Бизнес тапсырыс[ {order}][ «{service}»] бойынша ақшаны алғанын растамады. Мәліметтерді тексеріңіз.",
                "Payment not confirmed|The business did not confirm receiving money for order[ {order}][ «{service}»]. Check the details.");
        reg("client,business", "payment_return_requested", Category.ORDERS, true,
                "Запрошен возврат|По заказу[ {order}][ «{service}»] запрошен возврат денег. Проверьте детали.",
                "Қайтару сұралды|Тапсырыс[ {order}][ «{service}»] бойынша ақшаны қайтару сұралды. Мәліметтерді тексеріңіз.",
                "Return requested|A money return was requested for order[ {order}][ «{service}»]. Check the details.");
        reg("client", "payment_return_sent", Category.ORDERS, true,
                "Бизнес сообщил о возврате|По заказу[ {order}][ «{service}»] бизнес сообщил о возврате денег. Подтвердите получение.",
                "Бизнес қайтарғанын хабарлады|Тапсырыс[ {order}][ «{service}»] бойынша бизнес ақшаны қайтарғанын хабарлады. Алғаныңызды растаңыз.",
                "Business reported a return|The business reported returning money for order[ {order}][ «{service}»]. Confirm receipt.");
        reg("business", "payment_return_rejected", Category.ORDERS, true,
                "Клиент не получил возврат|По заказу[ {order}][ «{service}»] клиент сообщил, что возврат не поступил.",
                "Клиент қайтаруды алмады|Тапсырыс[ {order}][ «{service}»] бойынша клиент қайтарым түспегенін хабарлады.",
                "Return not received|The customer reported not receiving the return for order[ {order}][ «{service}»].");
        reg("business,pro", "dispute_opened", Category.SUPPORT, true,
                "Открыт спор|По заказу[ {order}] открыт спор. Ответьте в приложении.",
                "Дау ашылды|Тапсырыс[ {order}] бойынша дау ашылды. Қолданбада жауап беріңіз.",
                "Dispute opened|A dispute was opened for order[ {order}]. Reply in the app.");
        reg("client", "dispute_opened", Category.SUPPORT, true,
                "Открыт спор|Компания открыла спор по заказу[ {order}]. Ответьте в приложении.",
                "Дау ашылды|Компания тапсырыс[ {order}] бойынша дау ашты. Қолданбада жауап беріңіз.",
                "Dispute opened|The company opened a dispute for order[ {order}]. Reply in the app.");
        reg("business,pro", "dispute_resolved", Category.SUPPORT, true,
                "Спор решён|Спор по заказу[ {order}] решён. Решение — в приложении.",
                "Дау шешілді|Тапсырыс[ {order}] бойынша дау шешілді. Шешім қолданбада.",
                "Dispute resolved|The dispute for order[ {order}] was resolved. See the decision in the app.");
        reg("business,pro", "dispute_rejected", Category.SUPPORT, true,
                "Спор отклонён|Обращение по заказу[ {order}] отклонено. Подробности — в приложении.",
                "Дау қабылданбады|Тапсырыс[ {order}] бойынша өтініш қабылданбады. Толығырақ қолданбада.",
                "Dispute rejected|The dispute for order[ {order}] was rejected. Details are in the app.");
        reg("business", "dispute_message", Category.SUPPORT, true,
                "Новое сообщение по спору|Новое сообщение по обращению[ по заказу {order}]. Ответьте в приложении.",
                "Дау бойынша жаңа хабарлама|Өтініш бойынша[ тапсырыс {order}] жаңа хабарлама келді. Қолданбада жауап беріңіз.",
                "New dispute message|New message on the dispute[ for order {order}]. Reply in the app.");

        // ---- Pro ----------------------------------------------------------------------------------------------------
        reg("pro", "assign", Category.ORDERS, true,
                "Новое назначение|Вам назначен заказ[ {order}].[ «{service}».][ Начало: {when}.]",
                "Жаңа тағайындау|Сізге тапсырыс[ {order}] тағайындалды.[ «{service}».][ Басталуы: {when}.]",
                "New assignment|Order[ {order}] is assigned to you.[ «{service}».][ Starts {when}.]");
        reg("pro", "unassign", Category.ORDERS, true,
                "Заказ передан другому специалисту|Заказ[ {order}][ «{service}»] назначен другому специалисту. Выезжать не нужно.",
                "Тапсырыс басқа маманға берілді|Тапсырыс[ {order}][ «{service}»] басқа маманға тағайындалды. Баруға қажет емес.",
                "Order reassigned|Order[ {order}][ «{service}»] was assigned to another specialist. No visit is needed.");
        reg("pro", "reschedule", Category.ORDERS, true,
                "Расписание изменено|Проверьте обновлённое время заказа[ {order}].[ Новое время: {when}.]",
                "Кесте өзгерді|Тапсырыстың[ {order}] жаңартылған уақытын тексеріңіз.[ Жаңа уақыт: {when}.]",
                "Schedule changed|Check the updated time of order[ {order}].[ New time: {when}.]");
        reg("pro", "cancel", Category.ORDERS, true,
                "Заказ отменён|Заказ[ {order}][ «{service}»] отменён. Выезжать не нужно.",
                "Тапсырыс тоқтатылды|Тапсырыс[ {order}][ «{service}»] тоқтатылды. Баруға қажет емес.",
                "Order cancelled|Order[ {order}][ «{service}»] was cancelled. No visit is needed.");
        reg("pro", "work_due", Category.REMINDERS, true,
                "Предстоящий визит|Скоро начнётся выполнение заказа[ {order}].[ «{service}».][ Начало: {when}.]",
                "Алда келетін визит|Тапсырыстың[ {order}] орындалуы жақында басталады.[ «{service}».][ Басталуы: {when}.]",
                "Upcoming visit|Order[ {order}] starts soon.[ «{service}».][ Starts {when}.]");

        // ---- Control ------------------------------------------------------------------------------------------------
        reg("control", "dispute_opened", Category.SUPPORT, true,
                "Новый спор|Требуется рассмотрение обращения[ по заказу {order}].",
                "Жаңа дау|Өтінішті[ тапсырыс {order} бойынша] қарау қажет.",
                "New dispute|A dispute needs review[ for order {order}].");
        reg("control", "sla_unassigned", Category.REMINDERS, true,
                "Нарушение SLA: нет специалиста|Заказ[ {order}][ «{service}»] подтверждён, визит скоро[ ({when})], специалист не назначен.",
                "SLA бұзылды: маман жоқ|Тапсырыс[ {order}][ «{service}»] расталды, визит жақын[ ({when})], маман тағайындалмаған.",
                "SLA breach: no specialist|Order[ {order}][ «{service}»] is confirmed and the visit is near[ ({when})], but no specialist is assigned.");
        reg("control", "sla_dispute", Category.REMINDERS, true,
                "Нарушение SLA: спор без ответа|Спор[ по заказу {order}] открыт более 24 часов без ответа.",
                "SLA бұзылды: дауға жауап жоқ|Дау[ тапсырыс {order} бойынша] 24 сағаттан астам жауапсыз ашық тұр.",
                "SLA breach: dispute unanswered|The dispute[ for order {order}] has been open for over 24 hours without a reply.");
        reg("control", "problem_reported", Category.SUPPORT, true,
                "Проблема по заказу|Сообщено о проблеме по заказу[ {order}]. Требуется внимание.",
                "Тапсырыс бойынша мәселе|Тапсырыс[ {order}] бойынша мәселе хабарланды. Назар аудару қажет.",
                "Order problem|A problem was reported for order[ {order}]. Attention required.");
        reg("control", "application_submitted", Category.ORDERS, false,
                "Новая заявка партнёра|Поступила заявка на подключение партнёра.",
                "Серіктестің жаңа өтінімі|Серіктесті қосуға өтінім түсті.",
                "New partner application|A partner onboarding application was submitted.");

        // ---- Verification decisions ------------------------------------------------------------------------------
        reg("business,pro", "verification_approved", Category.SUPPORT, false,
                "Проверка пройдена|Ваш запрос на проверку одобрен.",
                "Тексеру өтті|Тексеру сұрауыңыз мақұлданды.",
                "Verification approved|Your verification request was approved.");
        reg("business,pro", "verification_rejected", Category.SUPPORT, false,
                "Проверка отклонена|Запрос на проверку отклонён. Причина — в приложении.",
                "Тексеру қабылданбады|Тексеру сұрауы қабылданбады. Себебі қолданбада.",
                "Verification rejected|Your verification request was rejected. See the reason in the app.");
        reg("business,pro", "verification_revoked", Category.SUPPORT, false,
                "Проверка отозвана|Ранее одобренная проверка отозвана. Причина — в приложении.",
                "Тексеру кері қайтарылды|Бұрын мақұлданған тексеру кері қайтарылды. Себебі қолданбада.",
                "Verification revoked|An approved verification was revoked. See the reason in the app.");
        reg("business,pro", "verification_expired", Category.SUPPORT, false,
                "Срок проверки истёк|Срок действия проверки истёк. Подайте запрос снова.",
                "Тексеру мерзімі өтті|Тексерудің мерзімі аяқталды. Сұрауды қайта жіберіңіз.",
                "Verification expired|A verification has expired. Submit a new request.");
    }

    // ---- Public API ------------------------------------------------------------------------------------------------

    /** True when a template exists for this exact (domain, app, action). */
    public static boolean has(String domain, String app, String action) {
        return CATALOG.containsKey(domain + ":" + app + ":" + action);
    }

    /** True for events that are never pushed to this app (internal steps). */
    public static boolean silent(String domain, String app, String action) {
        Tpl t = CATALOG.get(domain + ":" + app + ":" + action);
        return t != null && t.silent();
    }

    public static PushContent render(Facts f) {
        Tpl t = CATALOG.get(f.domain() + ":" + f.app() + ":" + f.action());
        String lang = Map.of("ru", "ru", "kk", "kk", "en", "en").getOrDefault(f.locale() == null ? "ru" : f.locale(), "ru");
        if (t == null) { // unknown event: neutral text, never a raw key
            return new PushContent(APP_TITLE, generic(lang), Category.ORDERS.channel, false);
        }
        if (f.hideDetails()) {
            return new PushContent(APP_TITLE, privateBody(lang, t), t.category().channel, t.high());
        }
        String[] text = t.text().get(lang);
        Map<String, String> values = new HashMap<>();
        if (notBlank(f.orderNumber())) values.put("order", "№" + f.orderNumber().trim());
        if (notBlank(f.service())) values.put("service", f.service().trim());
        if (f.slot() != null) values.put("when", when(f.slot(), f.now(), lang));
        String status = status(f.status(), lang);
        if (status != null) values.put("status", status);
        return new PushContent(fill(text[0], values), fill(text[1], values), t.category().channel, t.high());
    }

    // ---- Rendering -------------------------------------------------------------------------------------------------

    static final String APP_TITLE = "ZANGAR";
    private static final Pattern GROUP = Pattern.compile("\\[([^\\[\\]]*)]");
    private static final Pattern HOLDER = Pattern.compile("\\{(order|service|when|status)}");

    static String fill(String template, Map<String, String> values) {
        Matcher g = GROUP.matcher(template);
        StringBuilder out = new StringBuilder();
        while (g.find()) {
            String inner = g.group(1);
            g.appendReplacement(out, Matcher.quoteReplacement(missing(inner, values) ? "" : substitute(inner, values)));
        }
        g.appendTail(out);
        String s = substitute(out.toString(), values); // placeholders outside groups: drop what is missing
        return s.replaceAll("\\{[a-z]+}", "").replaceAll("\\s+", " ").replaceAll("\\s+([.,:;!?])", "$1").trim();
    }

    private static boolean missing(String inner, Map<String, String> values) {
        Matcher m = HOLDER.matcher(inner);
        while (m.find()) if (!values.containsKey(m.group(1))) return true;
        return false;
    }

    private static String substitute(String s, Map<String, String> values) {
        Matcher m = HOLDER.matcher(s);
        StringBuilder out = new StringBuilder();
        while (m.find()) m.appendReplacement(out, Matcher.quoteReplacement(values.getOrDefault(m.group(1), "")));
        m.appendTail(out);
        return out.toString();
    }

    private static boolean notBlank(String s) { return s != null && !s.isBlank(); }

    // ---- Dates and status ------------------------------------------------------------------------------------------

    private static final String[] RU_MONTHS = {"января", "февраля", "марта", "апреля", "мая", "июня", "июля", "августа", "сентября", "октября", "ноября", "декабря"};
    private static final String[] KK_MONTHS = {"қаңтарда", "ақпанда", "наурызда", "сәуірде", "мамырда", "маусымда", "шілдеде", "тамызда", "қыркүйекте", "қазанда", "қарашада", "желтоқсанда"};
    private static final String[] EN_MONTHS = {"Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"};
    private static final DateTimeFormatter HM = DateTimeFormatter.ofPattern("HH:mm");

    /** Visit time in the service time zone: today/tomorrow wording, else the date. */
    static String when(OffsetDateTime slot, Instant now, String lang) {
        var local = slot.atZoneSameInstant(ZONE);
        LocalDate today = (now == null ? Instant.now() : now).atZone(ZONE).toLocalDate();
        LocalDate day = local.toLocalDate();
        String time = local.format(HM);
        long diff = java.time.temporal.ChronoUnit.DAYS.between(today, day);
        int mi = local.getMonthValue() - 1;
        return switch (lang) {
            case "kk" -> (diff == 0 ? "бүгін" : diff == 1 ? "ертең" : local.getDayOfMonth() + " " + KK_MONTHS[mi]) + " сағат " + time;
            case "en" -> (diff == 0 ? "today" : diff == 1 ? "tomorrow" : EN_MONTHS[mi] + " " + local.getDayOfMonth()) + " at " + time;
            default -> (diff == 0 ? "сегодня" : diff == 1 ? "завтра" : local.getDayOfMonth() + " " + RU_MONTHS[mi]) + " в " + time;
        };
    }

    private static String status(String s, String lang) {
        if (s == null) return null;
        String[] v = switch (s) {
            case "pending" -> new String[]{"ожидает подтверждения", "растауды күтуде", "awaiting confirmation"};
            case "confirmed" -> new String[]{"подтверждён", "расталды", "confirmed"};
            case "assigned" -> new String[]{"специалист назначен", "маман тағайындалды", "specialist assigned"};
            case "accepted" -> new String[]{"принят специалистом", "маман қабылдады", "accepted by the specialist"};
            case "en_route" -> new String[]{"специалист в пути", "маман жолда", "specialist on the way"};
            case "arrived" -> new String[]{"специалист на месте", "маман жетті", "specialist on site"};
            case "in_progress" -> new String[]{"в работе", "орындалуда", "in progress"};
            case "completed" -> new String[]{"завершён", "аяқталды", "completed"};
            case "declined" -> new String[]{"отклонён", "қабылданбады", "declined"};
            case "cancelled" -> new String[]{"отменён", "тоқтатылды", "cancelled"};
            default -> null;
        };
        return v == null ? null : v[switch (lang) { case "kk" -> 1; case "en" -> 2; default -> 0; }];
    }

    // ---- Privacy mode and fallbacks --------------------------------------------------------------------------------

    private static String privateBody(String lang, Tpl t) {
        return switch (t.category()) {
            case REMINDERS -> switch (lang) { case "kk" -> "Еске салу. Қолданбаны ашыңыз."; case "en" -> "Reminder. Open the app."; default -> "Напоминание. Откройте приложение."; };
            case SUPPORT -> switch (lang) { case "kk" -> "Жаңа хабарлама. Қолданбаны ашыңыз."; case "en" -> "New message. Open the app."; default -> "Новое сообщение. Откройте приложение."; };
            default -> generic(lang);
        };
    }

    private static String generic(String lang) {
        return switch (lang) { case "kk" -> "Тапсырыс бойынша жаңалық. Қолданбаны ашыңыз."; case "en" -> "Order update. Open the app."; default -> "Обновление по заказу. Откройте приложение."; };
    }
}
