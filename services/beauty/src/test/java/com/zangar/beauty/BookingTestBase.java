package com.zangar.beauty;

import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.JwtRequestPostProcessor;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

/** Seeding helpers of the booking, salon and payment API tests. */
@SpringBootTest
@AutoConfigureMockMvc
abstract class BookingTestBase extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    static final ZoneId ZONE = ZoneId.of("Asia/Almaty");
    static final UUID BARBER = UUID.fromString("00000000-0000-4000-8000-000000000101");
    static final UUID NAILS = UUID.fromString("00000000-0000-4000-8000-000000000104");
    static final ObjectMapper JSON = new ObjectMapper();

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    record Salon(String id, String biz) {}

    @BeforeEach
    void cleanup() {
        for (String table : List.of("user_notification_state", "review", "completion_confirmation", "appointment_event",
                "appointment_request", "specialist_time_off", "specialist_schedule", "specialist_break",
                "specialist_invite_failure", "pro_role_grant", "specialist_account_event", "specialist_invite", "service_offer_image", "service_offer", "partner_schedule",
                "specialist", "partner_member", "partner")) {
            jdbc.sql("DELETE FROM " + table).update();
        }
    }

    static JwtRequestPostProcessor as(String subject, String role) {
        return jwt().jwt(j -> j.subject(subject)).authorities(new SimpleGrantedAuthority("ROLE_" + role));
    }

    static JwtRequestPostProcessor control() {
        return jwt().jwt(j -> j.subject("ctl-1").audience(List.of("zangar-api", "zangar-control-api")))
                .authorities(new SimpleGrantedAuthority("ROLE_control"));
    }

    JsonNode body(MvcResult result) throws Exception {
        return JSON.readTree(result.getResponse().getContentAsString());
    }

    JsonNode ok(MockHttpServletRequestBuilder request) throws Exception {
        return body(mvc.perform(request).andExpect(status().is2xxSuccessful()).andReturn());
    }

    static LocalDate futureDate() {
        return LocalDate.now(ZONE).plusDays(2);
    }

    static String slot(String time) {
        return ZonedDateTime.of(futureDate(), LocalTime.parse(time), ZONE).toOffsetDateTime().toString();
    }

    Salon salon(String name) throws Exception {
        return salon(name, null, null);
    }

    Salon salon(String name, Double latitude, Double longitude) throws Exception {
        String biz = "biz-" + UUID.randomUUID();
        String location = latitude == null ? "" : ",\"latitude\":" + latitude + ",\"longitude\":" + longitude;
        String content = "{\"name\":\"" + name + "\",\"city\":\"almaty\",\"addressText\":\"Abay 1\",\"memberSubject\":\"" + biz + "\"" + location + "}";
        String id = ok(post("/api/v1/control/partners").with(control()).contentType("application/json").content(content))
                .get("id").asString();
        schedule(biz, "09:00:00", "20:00:00");
        return new Salon(id, biz);
    }

    void schedule(String biz, String from, String to) throws Exception {
        StringBuilder days = new StringBuilder();
        for (int weekday = 1; weekday <= 7; weekday++) {
            if (weekday > 1) days.append(',');
            days.append("{\"weekday\":" + weekday + ",\"startTime\":\"" + from + "\",\"endTime\":\"" + to + "\"}");
        }
        mvc.perform(put("/api/v1/partner/schedule").with(as(biz, "business"))
                .contentType("application/json").content("{\"days\":[" + days + "]}")).andExpect(status().isNoContent());
    }

    String specialist(Salon salon, String name) throws Exception {
        return ok(post("/api/v1/partner/specialists").with(as(salon.biz(), "business"))
                .contentType("application/json").content("{\"name\":\"" + name + "\"}")).get("id").asString();
    }

    String service(Salon salon, String title, int price, int duration, int buffer) throws Exception {
        return service(salon, title, price, duration, buffer, BARBER);
    }

    String service(Salon salon, String title, int price, int duration, int buffer, UUID category) throws Exception {
        String content = "{\"categoryId\":\"" + category + "\",\"titleRu\":\"" + title + "\",\"priceType\":\"fixed\","
                + "\"priceFromTenge\":" + price + ",\"durationMinutes\":" + duration + ",\"bufferMinutes\":" + buffer + ",\"active\":true}";
        return ok(post("/api/v1/partner/services").with(as(salon.biz(), "business"))
                .contentType("application/json").content(content)).get("id").asString();
    }

    static String bookingJson(String serviceId, String specialistId, String slot) {
        String specialist = specialistId == null ? "" : "\"specialistId\":\"" + specialistId + "\",";
        return "{\"serviceId\":\"" + serviceId + "\"," + specialist + "\"slotStart\":\"" + slot + "\"}";
    }

    MockHttpServletRequestBuilder booking(String consumer, String content) {
        return post("/api/v1/consumer/appointments").with(as(consumer, "consumer"))
                .header("Idempotency-Key", "key-" + UUID.randomUUID()).contentType("application/json").content(content);
    }

    String book(String consumer, String serviceId, String specialistId, String slot) throws Exception {
        return ok(booking(consumer, bookingJson(serviceId, specialistId, slot))).get("id").asString();
    }

    /** Drives a booking with a chosen specialist to a completed visit. */
    String completed(Salon salon, String consumer, String serviceId, String specialistId, String time) throws Exception {
        String id = book(consumer, serviceId, specialistId, slot(time));
        drive(salon, id, "confirm", "start", "complete");
        return id;
    }

    void drive(Salon salon, String id, String... actions) throws Exception {
        for (String action : actions) {
            ok(post("/api/v1/partner/appointments/" + id + "/" + action).with(as(salon.biz(), "business")));
        }
    }
}
