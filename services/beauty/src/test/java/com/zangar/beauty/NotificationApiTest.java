package com.zangar.beauty;

import static org.hamcrest.Matchers.containsString;
import static org.hamcrest.Matchers.not;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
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
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

/** Derived notifications: only real appointment events, scoped by role, monotonic read marker. */
@SpringBootTest
@AutoConfigureMockMvc
class NotificationApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    private static final ZoneId ZONE = ZoneId.of("Asia/Almaty");
    private static final UUID BARBER_CATEGORY = UUID.fromString("00000000-0000-4000-8000-000000000101");
    private static final ObjectMapper JSON = new ObjectMapper();

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    private record Scenario(String bizA, String bizB, String proA, String proB, String specialistA, String specialistB, String serviceId) {}

    @BeforeEach
    void cleanup() {
        jdbc.sql("DELETE FROM user_notification_state").update();
        jdbc.sql("DELETE FROM review").update();
        jdbc.sql("DELETE FROM completion_confirmation").update();
        jdbc.sql("DELETE FROM appointment_event").update();
        jdbc.sql("DELETE FROM appointment_request").update();
        jdbc.sql("DELETE FROM specialist_time_off").update();
        jdbc.sql("DELETE FROM service_offer_image").update();
        jdbc.sql("DELETE FROM service_offer").update();
        jdbc.sql("DELETE FROM partner_schedule").update();
        jdbc.sql("DELETE FROM specialist").update();
        jdbc.sql("DELETE FROM partner_member").update();
        jdbc.sql("DELETE FROM partner").update();
    }

    private static JwtRequestPostProcessor as(String subject, String role) {
        return jwt().jwt(j -> j.subject(subject)).authorities(new SimpleGrantedAuthority("ROLE_" + role));
    }

    private static JwtRequestPostProcessor control() {
        return jwt().jwt(j -> j.subject("ctl-1").audience(List.of("zangar-api", "zangar-control-api")))
                .authorities(new SimpleGrantedAuthority("ROLE_control"));
    }

    private JsonNode body(MvcResult result) throws Exception {
        return JSON.readTree(result.getResponse().getContentAsString());
    }

    private String slot(LocalDate date, String time) {
        return java.time.ZonedDateTime.of(date, LocalTime.parse(time), ZONE).toOffsetDateTime().toString();
    }

    private Scenario scenario() throws Exception {
        String bizA = "biz-a-" + UUID.randomUUID();
        String bizB = "biz-b-" + UUID.randomUUID();
        String proA = "pro-a-" + UUID.randomUUID();
        String proB = "pro-b-" + UUID.randomUUID();
        for (String[] partner : new String[][]{{"A Salon", bizA}, {"B Salon", bizB}}) {
            mvc.perform(post("/api/v1/control/partners").with(control()).contentType("application/json")
                            .content("{\"name\":\"" + partner[0] + "\",\"city\":\"almaty\",\"memberSubject\":\"" + partner[1] + "\"}"))
                    .andExpect(status().isCreated());
        }
        StringBuilder days = new StringBuilder();
        for (int weekday = 1; weekday <= 7; weekday++) {
            if (weekday > 1) days.append(',');
            days.append("{\"weekday\":").append(weekday).append(",\"startTime\":\"09:00:00\",\"endTime\":\"20:00:00\"}");
        }
        mvc.perform(put("/api/v1/partner/schedule").with(as(bizA, "business"))
                        .contentType("application/json").content("{\"days\":[" + days + "]}"))
                .andExpect(status().isNoContent());
        String specialistA = createSpecialist(bizA, "Ada", proA);
        String specialistB = createSpecialist(bizA, "Ben", proB);
        String serviceId = body(mvc.perform(post("/api/v1/partner/services").with(as(bizA, "business"))
                        .contentType("application/json")
                        .content("{\"categoryId\":\"" + BARBER_CATEGORY + "\",\"titleRu\":\"Haircut\",\"priceType\":\"fixed\","
                                + "\"priceFromTenge\":5000,\"durationMinutes\":60,\"bufferMinutes\":0,\"active\":true}"))
                .andExpect(status().isCreated()).andReturn()).get("id").asString();
        return new Scenario(bizA, bizB, proA, proB, specialistA, specialistB, serviceId);
    }

    private String createSpecialist(String biz, String name, String proSubject) throws Exception {
        String id = body(mvc.perform(post("/api/v1/partner/specialists").with(as(biz, "business"))
                        .contentType("application/json").content("{\"name\":\"" + name + "\"}"))
                .andExpect(status().isCreated()).andReturn()).get("id").asString();
        jdbc.sql("UPDATE specialist SET subject = :subject WHERE id = CAST(:id AS uuid)")
                .param("subject", proSubject).param("id", id).update();
        return id;
    }

    private String createAppointment(Scenario s, String consumer, String key, String specialistId) throws Exception {
        String specialist = specialistId == null ? "" : "\"specialistId\":\"" + specialistId + "\",";
        LocalDate date = LocalDate.now(ZONE).plusDays(2);
        return body(mvc.perform(post("/api/v1/consumer/appointments").with(as(consumer, "consumer"))
                        .header("Idempotency-Key", key).contentType("application/json")
                        .content("{\"serviceId\":\"" + s.serviceId() + "\"," + specialist + "\"slotStart\":\"" + slot(date, "10:00") + "\"}"))
                .andExpect(status().isCreated()).andReturn()).get("id").asString();
    }

    @Test
    void consumerFeedDerivesOnlyOtherActorsAndReadMarkerIsMonotonic() throws Exception {
        Scenario s = scenario();
        String id = createAppointment(s, "consumer-1", "notif-key-01", s.specialistA());

        mvc.perform(get("/api/v1/me/notifications").with(as("consumer-1", "consumer")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.unread").value(0)).andExpect(jsonPath("$.items.length()").value(0));
        mvc.perform(post("/api/v1/partner/appointments/" + id + "/confirm").with(as(s.bizA(), "business")))
                .andExpect(status().isOk());
        mvc.perform(get("/api/v1/me/notifications").with(as("consumer-1", "consumer")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.unread").value(1))
                .andExpect(jsonPath("$.items[0].action").value("confirm")).andExpect(jsonPath("$.items[0].read").value(false));
        mvc.perform(post("/api/v1/me/notifications/read").with(as("consumer-1", "consumer")))
                .andExpect(status().isNoContent());
        mvc.perform(get("/api/v1/me/notifications").with(as("consumer-1", "consumer")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.unread").value(0)).andExpect(jsonPath("$.items[0].read").value(true));

        mvc.perform(post("/api/v1/pro/appointments/" + id + "/accept").with(as(s.proA(), "pro")))
                .andExpect(status().isOk());
        mvc.perform(get("/api/v1/me/notifications").with(as("consumer-1", "consumer")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.unread").value(1));
    }

    @Test
    void partnerFeedIsTenantScopedAndHidesConsumerCancelReason() throws Exception {
        Scenario s = scenario();
        String id = createAppointment(s, "consumer-1", "notif-key-02", s.specialistA());

        mvc.perform(get("/api/v1/partner/notifications").with(as(s.bizA(), "business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.unread").value(1)).andExpect(jsonPath("$.items[0].action").value("create"));
        mvc.perform(get("/api/v1/partner/notifications").with(as(s.bizB(), "business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.unread").value(0)).andExpect(jsonPath("$.items.length()").value(0));

        mvc.perform(post("/api/v1/consumer/appointments/" + id + "/cancel").with(as("consumer-1", "consumer"))
                        .contentType("application/json").content("{\"reason\":\"secret reason\"}"))
                .andExpect(status().isOk());
        mvc.perform(get("/api/v1/partner/notifications").with(as(s.bizA(), "business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.items[0].action").value("cancel"))
                .andExpect(content().string(not(containsString("secret reason"))));
    }

    @Test
    void proFeedSeesOnlyAssignmentsAndOtherActors() throws Exception {
        Scenario s = scenario();
        String id = createAppointment(s, "consumer-1", "notif-key-03", null);

        mvc.perform(post("/api/v1/partner/appointments/" + id + "/confirm").with(as(s.bizA(), "business")))
                .andExpect(status().isOk());
        mvc.perform(get("/api/v1/pro/notifications").with(as(s.proB(), "pro")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.unread").value(0));
        mvc.perform(post("/api/v1/partner/appointments/" + id + "/assign").with(as(s.bizA(), "business"))
                        .contentType("application/json").content("{\"specialistId\":\"" + s.specialistB() + "\"}"))
                .andExpect(status().isOk());
        mvc.perform(get("/api/v1/pro/notifications").with(as(s.proB(), "pro")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.unread").value(1)).andExpect(jsonPath("$.items[0].action").value("assign"));
        mvc.perform(get("/api/v1/pro/notifications").with(as(s.proA(), "pro")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.unread").value(0));
    }

    @Test
    void unlinkedBusinessAndProAreRejected() throws Exception {
        scenario();
        mvc.perform(get("/api/v1/partner/notifications").with(as("unlinked-" + UUID.randomUUID(), "business")))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("not_a_partner"));
        mvc.perform(get("/api/v1/pro/notifications").with(as("unlinked-" + UUID.randomUUID(), "pro")))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("not_a_specialist"));
    }
}
