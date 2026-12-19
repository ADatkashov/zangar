package com.zangar.homeservices;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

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

import com.zangar.homeservices.notifications.*;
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
                        {"city":"almaty","title":"Электрик","summary":"Электрик на дом","priceFrom":8000,"masterName":"Ерлан",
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
        var outcomes = new java.util.ArrayDeque<>(List.of(PushProvider.Result.RETRY, PushProvider.Result.SENT));
        var worker = new PushWorker(db, (token, content, data) -> {
            org.junit.jupiter.api.Assertions.assertEquals("Жаңа тапсырыс",content.title());
            org.junit.jupiter.api.Assertions.assertTrue(content.body().contains("«Электрик»"),content.body());
            org.junit.jupiter.api.Assertions.assertTrue(content.body().contains("№Z-"),content.body());
            for (String forbidden : List.of("Абая","25","Ерлан","8000"))
                org.junit.jupiter.api.Assertions.assertFalse(content.title().concat(content.body()).contains(forbidden),forbidden);
            org.junit.jupiter.api.Assertions.assertEquals(booking.toString(),data.get("bookingId"));
            org.junit.jupiter.api.Assertions.assertEquals(java.util.Set.of("domain","app","eventId","bookingId","action"),data.keySet());
            return outcomes.remove();
        }, new io.micrometer.core.instrument.simple.SimpleMeterRegistry());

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
}
