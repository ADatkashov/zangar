package com.zangar.beauty;

import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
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

/** Completion confirmation, moderated reviews and the Control appointment registry. */
@SpringBootTest
@AutoConfigureMockMvc
class ReviewApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    private static final ZoneId ZONE = ZoneId.of("Asia/Almaty");
    private static final UUID BARBER_CATEGORY = UUID.fromString("00000000-0000-4000-8000-000000000101");
    private static final ObjectMapper JSON = new ObjectMapper();

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    private record Scenario(String bizA, String bizB, String pro, String specialistId, String serviceId) {}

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
        String pro = "pro-a-" + UUID.randomUUID();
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
        String specialistId = body(mvc.perform(post("/api/v1/partner/specialists").with(as(bizA, "business"))
                        .contentType("application/json").content("{\"name\":\"Ada\"}"))
                .andExpect(status().isCreated()).andReturn()).get("id").asString();
        jdbc.sql("UPDATE specialist SET subject = :subject WHERE id = CAST(:id AS uuid)")
                .param("subject", pro).param("id", specialistId).update();
        String serviceId = body(mvc.perform(post("/api/v1/partner/services").with(as(bizA, "business"))
                        .contentType("application/json")
                        .content("{\"categoryId\":\"" + BARBER_CATEGORY + "\",\"titleRu\":\"Haircut\",\"priceType\":\"fixed\","
                                + "\"priceFromTenge\":5000,\"durationMinutes\":60,\"bufferMinutes\":0,\"active\":true}"))
                .andExpect(status().isCreated()).andReturn()).get("id").asString();
        return new Scenario(bizA, bizB, pro, specialistId, serviceId);
    }

    private String createSpecific(Scenario s, String consumer, String key) throws Exception {
        return createSpecificAt(s, consumer, key, LocalDate.now(ZONE).plusDays(2), "10:00");
    }

    private String createSpecificAt(Scenario s, String consumer, String key, LocalDate date, String time) throws Exception {
        return body(mvc.perform(post("/api/v1/consumer/appointments").with(as(consumer, "consumer"))
                        .header("Idempotency-Key", key).contentType("application/json")
                        .content("{\"serviceId\":\"" + s.serviceId() + "\",\"specialistId\":\"" + s.specialistId()
                                + "\",\"slotStart\":\"" + slot(date, time) + "\"}"))
                .andExpect(status().isCreated()).andReturn()).get("id").asString();
    }

    private String completeSpecific(Scenario s, String consumer, String key) throws Exception {
        return completeSpecificAt(s, consumer, key, LocalDate.now(ZONE).plusDays(2), "10:00");
    }

    private String completeSpecificAt(Scenario s, String consumer, String key, LocalDate date, String time) throws Exception {
        String id = createSpecificAt(s, consumer, key, date, time);
        mvc.perform(post("/api/v1/partner/appointments/" + id + "/confirm").with(as(s.bizA(), "business")))
                .andExpect(status().isOk());
        mvc.perform(post("/api/v1/pro/appointments/" + id + "/accept").with(as(s.pro(), "pro")))
                .andExpect(status().isOk());
        mvc.perform(post("/api/v1/pro/appointments/" + id + "/start").with(as(s.pro(), "pro")))
                .andExpect(status().isOk());
        mvc.perform(post("/api/v1/pro/appointments/" + id + "/complete").with(as(s.pro(), "pro")))
                .andExpect(status().isOk());
        return id;
    }

    @Test
    void completionConfirmationIsIdempotentAndReviewPublishesOnlyThroughControl() throws Exception {
        Scenario s = scenario();
        String id = completeSpecific(s, "consumer-1", "review-key-01");

        mvc.perform(post("/api/v1/consumer/appointments/" + id + "/confirm-completion").with(as("consumer-1", "consumer")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.completionConfirmedAt").isNotEmpty());
        mvc.perform(post("/api/v1/consumer/appointments/" + id + "/confirm-completion").with(as("consumer-1", "consumer")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.completionConfirmedAt").isNotEmpty());

        String review = "{\"rating\":5,\"punctual\":true,\"quality\":true,\"tidy\":true,\"comment\":\"Great\"}";
        String reviewId = body(mvc.perform(post("/api/v1/consumer/appointments/" + id + "/review").with(as("consumer-1", "consumer"))
                        .contentType("application/json").content(review))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.published").value(false)).andReturn()).get("id").asString();
        mvc.perform(post("/api/v1/consumer/appointments/" + id + "/review").with(as("consumer-1", "consumer"))
                        .contentType("application/json").content(review))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("review_exists"));

        mvc.perform(get("/api/v1/partner/appointments/" + id + "/review").with(as(s.bizA(), "business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.rating").value(5)).andExpect(jsonPath("$.consumerSubject").doesNotExist());
        mvc.perform(get("/api/v1/pro/reviews").with(as(s.pro(), "pro")))
                .andExpect(status().isOk()).andExpect(jsonPath("$[0].id").value(reviewId));
        mvc.perform(get("/api/v1/control/reviews?published=false").with(control()))
                .andExpect(status().isOk()).andExpect(jsonPath("$.items[0].id").value(reviewId));
        mvc.perform(put("/api/v1/control/reviews/" + reviewId + "/publication").with(control())
                        .contentType("application/json").content("{\"published\":true}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.published").value(true)).andExpect(jsonPath("$.publishedAt").isNotEmpty());
        mvc.perform(get("/api/v1/partner/reviews?published=true").with(as(s.bizA(), "business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$[0].id").value(reviewId));
        mvc.perform(get("/api/v1/consumer/appointments/" + id + "/review").with(as("consumer-1", "consumer")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.published").value(true));
    }

    @Test
    void reviewAndConfirmationRequireCompletedOwnAppointment() throws Exception {
        Scenario s = scenario();
        String pending = createSpecific(s, "consumer-1", "review-key-02");
        mvc.perform(post("/api/v1/consumer/appointments/" + pending + "/review").with(as("consumer-1", "consumer"))
                        .contentType("application/json").content("{\"rating\":4}"))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("invalid_state"));
        mvc.perform(post("/api/v1/consumer/appointments/" + pending + "/confirm-completion").with(as("consumer-1", "consumer")))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("invalid_state"));

        String completed = completeSpecificAt(s, "consumer-1", "review-key-03", LocalDate.now(ZONE).plusDays(3), "10:00");
        mvc.perform(post("/api/v1/consumer/appointments/" + completed + "/review").with(as("consumer-2", "consumer"))
                        .contentType("application/json").content("{\"rating\":4}"))
                .andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("appointment_not_found"));
        mvc.perform(get("/api/v1/partner/appointments/" + completed + "/review").with(as(s.bizB(), "business")))
                .andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("review_not_found"));
    }

    @Test
    void controlRegistryHidesConsumerIdentity() throws Exception {
        Scenario s = scenario();
        String id = createSpecific(s, "consumer-1", "review-key-04");

        mvc.perform(get("/api/v1/control/appointments?status=pending").with(control()))
                .andExpect(status().isOk()).andExpect(jsonPath("$.items[0].id").value(id));
        mvc.perform(get("/api/v1/control/appointments/" + id).with(control()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.appointment.consumerSubject").doesNotExist())
                .andExpect(jsonPath("$.appointment.consumerCancelReason").doesNotExist());
        mvc.perform(get("/api/v1/control/appointments")
                        .with(jwt().jwt(j -> j.subject("ctl-1")).authorities(new SimpleGrantedAuthority("ROLE_control"))))
                .andExpect(status().isForbidden());
    }
}
