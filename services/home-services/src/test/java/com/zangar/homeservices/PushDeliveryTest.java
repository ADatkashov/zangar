package com.zangar.homeservices;

import com.zangar.homeservices.notifications.application.PushWorker;
import com.zangar.homeservices.notifications.domain.PushContent;
import com.zangar.homeservices.notifications.domain.PushProvider;
import com.zangar.homeservices.notifications.infrastructure.NotificationOutboxRepository;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import tools.jackson.databind.ObjectMapper;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
class PushDeliveryTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    static final ObjectMapper JSON = new ObjectMapper();

    private String partner() throws Exception {
        String sub = "biz-" + UUID.randomUUID().toString().substring(0, 12);
        mvc.perform(post("/api/v1/control/partners").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"name\":\"Master " + sub + "\",\"memberSubject\":\"" + sub + "\"}")).andExpect(status().isCreated());
        // Bookable slots need an available specialist (B10 availability).
        mvc.perform(post("/api/v1/partner/specialists").with(BookingApiTest.as(sub, "business")).contentType("application/json")
                .content("{\"name\":\"Мастер " + sub + "\"}")).andExpect(status().isCreated());
        return sub;
    }

    private UUID offer(String business) throws Exception {
        MvcResult r = mvc.perform(post("/api/v1/partner/services").with(BookingApiTest.as(business, "business")).contentType("application/json")
                .content("""
                        {"city":"almaty","title":"Электрик","summary":"Электрик на дом","categoryId":"3f1c0001-0000-4000-8000-000000000001","priceFrom":8000,"masterName":"Ерлан",
                         "included":["Выезд"],"workStart":"09:00","workEnd":"13:00","slotMinutes":60,"rating":4.8,"reviews":12}"""))
                .andExpect(status().isCreated()).andReturn();
        return UUID.fromString(JSON.readTree(r.getResponse().getContentAsString()).get("id").asString());
    }

    private UUID book(String consumer, UUID offer, int day) throws Exception {
        MvcResult r = mvc.perform(post("/api/v1/booking-requests").with(BookingApiTest.as(consumer, "consumer")).header("Idempotency-Key", "k-" + UUID.randomUUID())
                .contentType("application/json").content("""
                        {"serviceId":"%s","slot":"%s","street":"ул. Абая 10","apartment":"25"}""".formatted(offer, BookingApiTest.slot(day, 10))))
                .andExpect(status().isCreated()).andReturn();
        return UUID.fromString(JSON.readTree(r.getResponse().getContentAsString()).get("id").asString());
    }
    @Autowired org.springframework.jdbc.core.simple.JdbcClient db;
    @Autowired com.zangar.homeservices.operators.application.OperatorDirectory operators;

    // The visit date and public order number can both legitimately contain the apartment digits.
    private record PublicFields(String orderNumber, int day) {
        String removePublicNumbers(String body) {
            return body.replaceFirst(java.util.regex.Pattern.quote("№" + orderNumber), "")
                    .replaceFirst("Уақыты: " + day + " ", "");
        }
    }

    @Test
    void publicNumbersDoNotMaskAddressOrPriceLeaks() {
        var fields = new PublicFields("Z-258000", 25);
        String publicText = "№Z-258000 Уақыты: 25 желтоқсанда сағат 10:00";
        org.junit.jupiter.api.Assertions.assertEquals(" желтоқсанда сағат 10:00", fields.removePublicNumbers(publicText));
        for (String privateValue : List.of("Абая", "25", "Ерлан", "8000")) {
            org.junit.jupiter.api.Assertions.assertTrue(fields.removePublicNumbers(publicText + " " + privateValue).contains(privateValue));
        }
    }

    @Test
    @org.springframework.transaction.annotation.Transactional
    void newOrderRetriesExactlyOnceAndDoesNotExposeAddress() throws Exception {
        String business = partner();
        UUID service = offer(business);
        UUID device = UUID.randomUUID();
        db.sql("""
            INSERT INTO notification_device(id,subject,app,installation_id,token,locale,updated_at)
            VALUES (:id,:sub,'business',:id,:token,'kk',now())
            """).param("id",device).param("sub",business).param("token",device.toString().repeat(4)).update();
        UUID booking = book("c-" + UUID.randomUUID().toString().substring(0, 12), service, 3);
        var publicFields = db.sql("SELECT order_number, slot_start FROM booking_request WHERE id = :id")
                .param("id", booking)
                .query((rs, n) -> new PublicFields(rs.getString("order_number"),
                        rs.getObject("slot_start", java.time.OffsetDateTime.class)
                                .atZoneSameInstant(java.time.ZoneId.of("Asia/Almaty")).getDayOfMonth()))
                .single();
        var outcomes = new java.util.ArrayDeque<>(List.of(PushProvider.Result.RETRY, PushProvider.Result.SENT));
        var worker = new PushWorker(new NotificationOutboxRepository(db), (token, content, data) -> {
            org.junit.jupiter.api.Assertions.assertEquals("Жаңа тапсырыс",content.title());
            org.junit.jupiter.api.Assertions.assertTrue(content.body().contains("«Электрик»"),content.body());
            org.junit.jupiter.api.Assertions.assertTrue(publicFields.orderNumber().startsWith("Z-"));
            org.junit.jupiter.api.Assertions.assertTrue(content.body().contains("№" + publicFields.orderNumber()));
            org.junit.jupiter.api.Assertions.assertTrue(content.body().contains("Уақыты: " + publicFields.day() + " "));
            String remaining = content.title() + publicFields.removePublicNumbers(content.body());
            for (String forbidden : List.of("Абая", "25", "Ерлан", "8000"))
                org.junit.jupiter.api.Assertions.assertFalse(remaining.contains(forbidden), forbidden);
            org.junit.jupiter.api.Assertions.assertEquals(booking.toString(),data.get("bookingId"));
            org.junit.jupiter.api.Assertions.assertEquals(java.util.Set.of("domain","app","eventId","bookingId","action"),data.keySet());
            return outcomes.remove();
        }, new io.micrometer.core.instrument.simple.SimpleMeterRegistry(), operators);

        for (String expected : List.of("queued", "accepted")) {
            db.sql("UPDATE notification_outbox SET due_at='-infinity' WHERE device_id=:d").param("d",device).update();
            org.junit.jupiter.api.Assertions.assertTrue(worker.deliverOne());
            var state = db.sql("SELECT status FROM notification_outbox WHERE device_id=:d").param("d",device).query(String.class).single();
            org.junit.jupiter.api.Assertions.assertEquals(expected,state);
        }
        org.junit.jupiter.api.Assertions.assertTrue(outcomes.isEmpty());
        org.junit.jupiter.api.Assertions.assertEquals(0, db.sql("""
                INSERT INTO notification_outbox(event_key,action,booking_id,device_id,subject,app)
                SELECT event_key,action,booking_id,device_id,subject,app FROM notification_outbox WHERE device_id=:d
                ON CONFLICT DO NOTHING
                """).param("d",device).update());
    }

    private UUID device(String subject, String app, String locale) {
        UUID id = UUID.randomUUID();
        db.sql("""
            INSERT INTO notification_device(id,subject,app,installation_id,token,locale,updated_at)
            VALUES (:id,:sub,:app,:id,:token,:loc,now())
            """).param("id",id).param("sub",subject).param("app",app).param("token",id.toString().repeat(4)).param("loc",locale).update();
        return id;
    }

    private String outboxStatus(UUID device, String action) {
        return db.sql("SELECT status FROM notification_outbox WHERE device_id=:d AND action=:a").param("d",device).param("a",action)
                .query(String.class).optional().orElse(null);
    }

    /** Accepts anything except this device, which must never be sent to (other tests may leave unrelated rows in the queue). */
    private static PushProvider never(UUID device) {
        return (token, content, data) -> {
            if (token.equals(device.toString().repeat(4))) throw new AssertionError("must not be sent");
            return PushProvider.Result.SENT;
        };
    }

    private void drain(PushWorker worker, UUID device, String action) {
        for (int i = 0; i < 50 && "queued".equals(outboxStatus(device, action)); i++) worker.deliverOne();
    }

    @Test
    @org.springframework.transaction.annotation.Transactional
    void switchedOffCategoryIsSuppressedAndNeverSent() throws Exception {
        String business = partner();
        UUID service = offer(business);
        UUID device = device(business, "business", "ru");
        db.sql("INSERT INTO notification_preference(subject,app,push_enabled,orders_enabled) VALUES(:s,'business',true,false)")
                .param("s",business).update();
        book("c-" + UUID.randomUUID().toString().substring(0, 12), service, 4);
        var worker = new PushWorker(new NotificationOutboxRepository(db), never(device), new io.micrometer.core.instrument.simple.SimpleMeterRegistry(), operators);
        db.sql("UPDATE notification_outbox SET due_at='-infinity' WHERE device_id=:d").param("d",device).update();
        drain(worker, device, "create");
        org.junit.jupiter.api.Assertions.assertEquals("suppressed",outboxStatus(device,"create"));
    }

    @Test
    @org.springframework.transaction.annotation.Transactional
    void assignmentRequiredIsOneRealReminderAndStopsWhenAssigned() throws Exception {
        String business = partner();
        UUID service = offer(business);
        UUID device = device(business, "business", "ru");
        UUID booking = book("c-" + UUID.randomUUID().toString().substring(0, 12), service, 4);
        db.sql("UPDATE booking_request SET status='confirmed' WHERE id=:b").param("b",booking).update();
        var worker = new PushWorker(new NotificationOutboxRepository(db), never(device), new io.micrometer.core.instrument.simple.SimpleMeterRegistry(), operators);
        worker.reminders();
        org.junit.jupiter.api.Assertions.assertNull(outboxStatus(device,"assign_due"),"no reminder before 30 minutes");
        db.sql("""
            INSERT INTO booking_event(booking_id,actor_role,actor_subject,action,from_status,to_status,created_at)
            VALUES(:b,'business',:s,'confirm','pending','confirmed',now()-interval '1 hour')
            """).param("b",booking).param("s",business).update();
        worker.reminders();
        worker.reminders();
        org.junit.jupiter.api.Assertions.assertEquals("queued",outboxStatus(device,"assign_due"));
        org.junit.jupiter.api.Assertions.assertEquals(1L,db.sql("SELECT count(*) FROM notification_outbox WHERE device_id=:d AND action='assign_due'")
                .param("d",device).query(Long.class).single());
        // A specialist gets assigned before delivery: the reminder is stale and must not be sent.
        UUID specialist = db.sql("SELECT id FROM specialist WHERE name LIKE :n").param("n","%"+business).query(UUID.class).single();
        db.sql("UPDATE booking_request SET specialist_id=:s,status='assigned' WHERE id=:b").param("s",specialist).param("b",booking).update();
        db.sql("UPDATE notification_outbox SET due_at='-infinity' WHERE device_id=:d AND action='assign_due'").param("d",device).update();
        drain(worker, device, "assign_due");
        org.junit.jupiter.api.Assertions.assertEquals("suppressed",outboxStatus(device,"assign_due"));
    }

    @Test
    @org.springframework.transaction.annotation.Transactional
    void reassignmentTellsOnlyTheFormerSpecialistOnceAndNeverTheNewOneTwice() throws Exception {
        String business = partner();
        UUID service = offer(business);
        UUID booking = book("c-" + UUID.randomUUID().toString().substring(0, 12), service, 4);
        UUID first = db.sql("SELECT id FROM specialist WHERE name LIKE :n").param("n","%"+business).query(UUID.class).single();
        mvc.perform(post("/api/v1/partner/specialists").with(BookingApiTest.as(business, "business")).contentType("application/json")
                .content("{\"name\":\"Второй " + business + "\"}")).andExpect(status().isCreated());
        UUID second = db.sql("SELECT id FROM specialist WHERE name LIKE :n").param("n","Второй " + business).query(UUID.class).single();
        String proA = "pro-a-" + UUID.randomUUID().toString().substring(0, 8), proB = "pro-b-" + UUID.randomUUID().toString().substring(0, 8);
        db.sql("UPDATE specialist SET subject=:s WHERE id=:i").param("s",proA).param("i",first).update();
        db.sql("UPDATE specialist SET subject=:s WHERE id=:i").param("s",proB).param("i",second).update();
        UUID devA = device(proA, "pro", "kk"), devB = device(proB, "pro", "ru");
        db.sql("UPDATE booking_request SET specialist_id=:s,status='assigned',version=version+1 WHERE id=:b").param("s",first).param("b",booking).update();
        db.sql("UPDATE booking_request SET specialist_id=:s,version=version+1 WHERE id=:b").param("s",second).param("b",booking).update();
        // Same specialist again is not a reassignment.
        db.sql("UPDATE booking_request SET specialist_id=:s,version=version+1 WHERE id=:b").param("s",second).param("b",booking).update();
        org.junit.jupiter.api.Assertions.assertEquals("queued",outboxStatus(devA,"unassign"));
        org.junit.jupiter.api.Assertions.assertNull(outboxStatus(devB,"unassign"));
        org.junit.jupiter.api.Assertions.assertEquals(1L,db.sql("SELECT count(*) FROM notification_outbox WHERE action='unassign' AND booking_id=:b")
                .param("b",booking).query(Long.class).single());
        var sent = new java.util.ArrayList<PushContent>();
        var worker = new PushWorker(new NotificationOutboxRepository(db), (token, content, data) -> { sent.add(content); return PushProvider.Result.SENT; },
                new io.micrometer.core.instrument.simple.SimpleMeterRegistry(), operators);
        db.sql("UPDATE notification_outbox SET due_at='-infinity' WHERE action='unassign' AND booking_id=:b").param("b",booking).update();
        drain(worker, devA, "unassign");
        org.junit.jupiter.api.Assertions.assertEquals("accepted",outboxStatus(devA,"unassign"));
        org.junit.jupiter.api.Assertions.assertTrue(sent.stream().anyMatch(c -> c.title().equals("Тапсырыс басқа маманға берілді")));
    }

    @Test
    @org.springframework.transaction.annotation.Transactional
    void anotherAccountNeverReceivesSomeoneElsesOrder() throws Exception {
        String business = partner();
        String stranger = partner();
        UUID service = offer(business);
        UUID strangerDevice = device(stranger, "business", "ru");
        book("c-" + UUID.randomUUID().toString().substring(0, 12), service, 4);
        org.junit.jupiter.api.Assertions.assertEquals(0L,db.sql("SELECT count(*) FROM notification_outbox WHERE device_id=:d")
                .param("d",strangerDevice).query(Long.class).single());
    }

    @Test
    @org.springframework.transaction.annotation.Transactional
    void controlPushReachesOnlyAnActiveOperator() {
        String active = "op-on-" + UUID.randomUUID().toString().substring(0, 8);
        String deactivated = "op-off-" + UUID.randomUUID().toString().substring(0, 8);
        String never = "op-none-" + UUID.randomUUID().toString().substring(0, 8);
        for (var row : java.util.Map.of(active, true, deactivated, false).entrySet())
            db.sql("""
                INSERT INTO control_operator(subject,display_name,role,active,invited_by,deactivated_at)
                VALUES (:s,'Op','support',:a,'ctl',CASE WHEN :a THEN NULL ELSE now() END)
                """).param("s", row.getKey()).param("a", row.getValue()).update();
        var sent = new java.util.ArrayList<String>();
        var worker = new PushWorker(new NotificationOutboxRepository(db),
                (token, content, data) -> { sent.add(token); return PushProvider.Result.SENT; },
                new io.micrometer.core.instrument.simple.SimpleMeterRegistry(), operators);
        for (String subject : List.of(active, deactivated, never)) {
            UUID device = device(subject, "control", "ru");
            db.sql("""
                INSERT INTO notification_outbox(event_key,action,device_id,subject,app,due_at)
                VALUES (:k,'application_submitted',:d,:s,'control','-infinity')
                """).param("k", "test:" + device).param("d", device).param("s", subject).update();
            drain(worker, device, "application_submitted");
            org.junit.jupiter.api.Assertions.assertEquals(subject.equals(active) ? "accepted" : "suppressed",
                    outboxStatus(device, "application_submitted"), subject);
            org.junit.jupiter.api.Assertions.assertEquals(subject.equals(active), sent.contains(device.toString().repeat(4)), subject);
        }
    }

    @Test
    @org.springframework.transaction.annotation.Transactional
    void controlPushIsRetriedWhenOperatorsCannotBeRead() {
        var broken = org.mockito.Mockito.mock(com.zangar.homeservices.operators.application.OperatorDirectory.class);
        org.mockito.Mockito.when(broken.roleOf(org.mockito.ArgumentMatchers.anyString()))
                .thenThrow(new IllegalStateException("primary unavailable"));
        var sent = new java.util.ArrayList<String>();
        var worker = new PushWorker(new NotificationOutboxRepository(db),
                (token, content, data) -> { sent.add(token); return PushProvider.Result.SENT; },
                new io.micrometer.core.instrument.simple.SimpleMeterRegistry(), broken);
        String subject = "op-" + UUID.randomUUID().toString().substring(0, 8);
        UUID device = device(subject, "control", "ru");
        db.sql("""
            INSERT INTO notification_outbox(event_key,action,device_id,subject,app,due_at)
            VALUES (:k,'application_submitted',:d,:s,'control','-infinity')
            """).param("k", "test:" + device).param("d", device).param("s", subject).update();
        org.junit.jupiter.api.Assertions.assertTrue(worker.deliverOne());
        org.junit.jupiter.api.Assertions.assertEquals("queued", outboxStatus(device, "application_submitted"));
        org.junit.jupiter.api.Assertions.assertTrue(sent.isEmpty());
    }
}
