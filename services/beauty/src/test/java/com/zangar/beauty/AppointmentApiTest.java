package com.zangar.beauty;

import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.time.LocalDate;
import java.time.LocalTime;
import java.time.OffsetDateTime;
import java.time.ZoneId;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.JwtRequestPostProcessor;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

/** Beauty appointments: duration/buffer slots, lifecycle, idempotency, cross-tenant isolation and DB race guard. */
@SpringBootTest
@AutoConfigureMockMvc
class AppointmentApiTest extends IntegrationBase {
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
        jdbc.sql("DELETE FROM specialist_schedule").update();
        jdbc.sql("DELETE FROM specialist_break").update();
        jdbc.sql("DELETE FROM specialist_invite_failure").update();
        jdbc.sql("DELETE FROM pro_role_grant").update();
        jdbc.sql("DELETE FROM specialist_account_event").update();
        jdbc.sql("DELETE FROM specialist_invite").update();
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

    private LocalDate futureDate() {
        return LocalDate.now(ZONE).plusDays(2);
    }

    private String slot(LocalDate date, String time) {
        return java.time.ZonedDateTime.of(date, LocalTime.parse(time), ZONE).toOffsetDateTime().toString();
    }

    private String createPartner(String name, String subject) throws Exception {
        String content = "{\"name\":\"" + name + "\",\"city\":\"almaty\",\"memberSubject\":\"" + subject + "\"}";
        return body(mvc.perform(post("/api/v1/control/partners").with(control()).contentType("application/json").content(content))
                .andExpect(status().isCreated()).andReturn()).get("id").asString();
    }

    private void scheduleAllDays(String biz) throws Exception {
        StringBuilder days = new StringBuilder();
        for (int weekday = 1; weekday <= 7; weekday++) {
            if (weekday > 1) days.append(',');
            days.append("{\"weekday\":").append(weekday).append(",\"startTime\":\"09:00:00\",\"endTime\":\"20:00:00\"}");
        }
        mvc.perform(put("/api/v1/partner/schedule").with(as(biz, "business"))
                        .contentType("application/json").content("{\"days\":[" + days + "]}"))
                .andExpect(status().isNoContent());
    }

    private String createSpecialist(String biz, String name) throws Exception {
        return body(mvc.perform(post("/api/v1/partner/specialists").with(as(biz, "business"))
                        .contentType("application/json").content("{\"name\":\"" + name + "\"}"))
                .andExpect(status().isCreated()).andReturn()).get("id").asString();
    }

    private void linkSpecialist(String specialistId, String proSubject) {
        jdbc.sql("UPDATE specialist SET subject = :subject WHERE id = CAST(:id AS uuid)")
                .param("subject", proSubject).param("id", specialistId).update();
    }

    private String createService(String biz) throws Exception {
        String content = "{\"categoryId\":\"" + BARBER_CATEGORY + "\",\"titleRu\":\"Haircut\",\"priceType\":\"fixed\","
                + "\"priceFromTenge\":5000,\"durationMinutes\":60,\"bufferMinutes\":15,\"active\":true}";
        return body(mvc.perform(post("/api/v1/partner/services").with(as(biz, "business"))
                        .contentType("application/json").content(content))
                .andExpect(status().isCreated()).andReturn()).get("id").asString();
    }

    private Scenario scenario(boolean linkSpecialists) throws Exception {
        String bizA = "biz-a-" + UUID.randomUUID();
        String bizB = "biz-b-" + UUID.randomUUID();
        String proA = "pro-a-" + UUID.randomUUID();
        String proB = "pro-b-" + UUID.randomUUID();
        createPartner("A Salon", bizA);
        createPartner("B Salon", bizB);
        scheduleAllDays(bizA);
        String specialistA = createSpecialist(bizA, "Ada");
        String specialistB = createSpecialist(bizA, "Ben");
        if (linkSpecialists) {
            linkSpecialist(specialistA, proA);
            linkSpecialist(specialistB, proB);
        }
        return new Scenario(bizA, bizB, proA, proB, specialistA, specialistB, createService(bizA));
    }

    private String appointmentContent(Scenario scenario, String specialistId, String slot) {
        String specialist = specialistId == null ? "" : "\"specialistId\":\"" + specialistId + "\",";
        return "{\"serviceId\":\"" + scenario.serviceId() + "\"," + specialist + "\"slotStart\":\"" + slot + "\"}";
    }

    private JsonNode createAppointment(String consumer, String key, Scenario scenario, String specialistId, String slot) throws Exception {
        return body(mvc.perform(post("/api/v1/consumer/appointments").with(as(consumer, "consumer"))
                        .header("Idempotency-Key", key).contentType("application/json")
                        .content(appointmentContent(scenario, specialistId, slot)))
                .andExpect(status().isCreated()).andReturn());
    }

    @Test
    void slotsRespectDurationBufferAndDatabaseExclusion() throws Exception {
        Scenario s = scenario(true);
        LocalDate date = futureDate();
        JsonNode created = createAppointment("consumer-1", "key-10000001", s, s.specialistA(), slot(date, "10:00"));
        String appointmentId = created.get("id").asString();

        mvc.perform(post("/api/v1/consumer/appointments").with(as("consumer-2", "consumer"))
                        .header("Idempotency-Key", "key-10000002").contentType("application/json")
                        .content(appointmentContent(s, s.specialistA(), slot(date, "10:30"))))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("slot_taken"));
        // 11:00 still overlaps the first appointment's 15-minute buffer (occupied until 11:15).
        mvc.perform(post("/api/v1/consumer/appointments").with(as("consumer-2", "consumer"))
                        .header("Idempotency-Key", "key-10000003").contentType("application/json")
                        .content(appointmentContent(s, s.specialistA(), slot(date, "11:00"))))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("slot_taken"));
        createAppointment("consumer-2", "key-10000004", s, s.specialistA(), slot(date, "11:15"));

        assertThatThrownBy(() -> jdbc.sql("""
                        INSERT INTO appointment_request (
                            id, service_id, partner_id, specialist_id, consumer_subject,
                            service_title_ru, partner_name, city, price_type, price_from_tenge, currency,
                            duration_minutes, buffer_minutes, slot_start, slot_end, status, idempotency_key)
                        SELECT gen_random_uuid(), service_id, partner_id, specialist_id, 'direct-consumer',
                               service_title_ru, partner_name, city, price_type, price_from_tenge, currency,
                               duration_minutes, buffer_minutes, slot_start + interval '30 minutes',
                               slot_end + interval '30 minutes', status, 'direct-key-1'
                        FROM appointment_request WHERE id = CAST(:id AS uuid)
                        """).param("id", appointmentId).update())
                .isInstanceOf(DataIntegrityViolationException.class);
    }

    @Test
    void createIsIdempotentAndRejectsKeyReuseWithDifferentPayload() throws Exception {
        Scenario s = scenario(true);
        LocalDate date = futureDate();
        JsonNode first = createAppointment("consumer-1", "same-key-1", s, s.specialistA(), slot(date, "10:00"));
        JsonNode replay = createAppointment("consumer-1", "same-key-1", s, s.specialistA(), slot(date, "10:00"));
        org.assertj.core.api.Assertions.assertThat(replay.get("id").asString()).isEqualTo(first.get("id").asString());

        mvc.perform(post("/api/v1/consumer/appointments").with(as("consumer-1", "consumer"))
                        .header("Idempotency-Key", "same-key-1").contentType("application/json")
                        .content(appointmentContent(s, s.specialistA(), slot(date, "12:00"))))
                .andExpect(status().isUnprocessableEntity())
                .andExpect(jsonPath("$.code").value("idempotency_key_reused"));
        mvc.perform(post("/api/v1/consumer/appointments").with(as("consumer-1", "consumer"))
                        .contentType("application/json").content(appointmentContent(s, s.specialistA(), slot(date, "12:00"))))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("idempotency_key_required"));
    }

    @Test
    void anySpecialistBookingFlowsThroughAssignAcceptStartComplete() throws Exception {
        Scenario s = scenario(true);
        JsonNode created = createAppointment("consumer-1", "any-key-001", s, null, slot(futureDate(), "10:00"));
        String id = created.get("id").asString();

        mvc.perform(post("/api/v1/partner/appointments/" + id + "/confirm").with(as(s.bizA(), "business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("confirmed"));
        mvc.perform(post("/api/v1/partner/appointments/" + id + "/assign").with(as(s.bizA(), "business"))
                        .contentType("application/json").content("{\"specialistId\":\"" + s.specialistB() + "\"}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("assigned"));
        mvc.perform(post("/api/v1/pro/appointments/" + id + "/accept").with(as(s.proA(), "pro")))
                .andExpect(status().isNotFound());
        mvc.perform(post("/api/v1/pro/appointments/" + id + "/accept").with(as(s.proB(), "pro")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("accepted"));
        mvc.perform(post("/api/v1/partner/appointments/" + id + "/start").with(as(s.bizA(), "business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("in_progress"));
        mvc.perform(post("/api/v1/pro/appointments/" + id + "/complete").with(as(s.proB(), "pro")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("completed"));
        mvc.perform(post("/api/v1/pro/appointments/" + id + "/complete").with(as(s.proB(), "pro")))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("invalid_state"));
    }

    @Test
    void timeOffBlocksRescheduleAndConsumerCancelReasonStaysPrivate() throws Exception {
        Scenario s = scenario(true);
        LocalDate date = futureDate();
        JsonNode created = createAppointment("consumer-1", "timeoffkey1", s, s.specialistA(), slot(date, "10:00"));
        String id = created.get("id").asString();
        String target = slot(date.plusDays(1), "10:00");
        String timeOff = body(mvc.perform(post("/api/v1/partner/specialists/" + s.specialistA() + "/time-off").with(as(s.bizA(), "business"))
                        .contentType("application/json")
                        .content("{\"startsAt\":\"" + slot(date.plusDays(1), "09:00") + "\",\"endsAt\":\"" + slot(date.plusDays(1), "12:00") + "\",\"reason\":\"Day off\"}"))
                .andExpect(status().isCreated()).andReturn()).get("id").asString();

        mvc.perform(post("/api/v1/consumer/appointments/" + id + "/reschedule").with(as("consumer-1", "consumer"))
                        .contentType("application/json").content("{\"slotStart\":\"" + target + "\"}"))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("slot_taken"));
        mvc.perform(delete("/api/v1/partner/specialists/" + s.specialistA() + "/time-off/" + timeOff).with(as(s.bizA(), "business")))
                .andExpect(status().isNoContent());
        mvc.perform(post("/api/v1/consumer/appointments/" + id + "/reschedule").with(as("consumer-1", "consumer"))
                        .contentType("application/json").content("{\"slotStart\":\"" + target + "\"}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.slotStart").value(org.hamcrest.Matchers.containsString(date.plusDays(1).toString())));

        mvc.perform(post("/api/v1/consumer/appointments/" + id + "/cancel").with(as("consumer-1", "consumer"))
                        .contentType("application/json").content("{\"reason\":\"Changed plans\"}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.consumerCancelReason").value("Changed plans"));
        mvc.perform(get("/api/v1/partner/appointments/" + id).with(as(s.bizA(), "business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.consumerCancelReason").doesNotExist());
    }

    @Test
    void appointmentListsOnlyReturnRowsForTheAuthenticatedOwner() throws Exception {
        Scenario s = scenario(true);
        String consumer = "owner-" + UUID.randomUUID();
        String id = createAppointment(consumer, "list-key-01", s, null, slot(futureDate(), "10:00")).get("id").asString();

        mvc.perform(get("/api/v1/consumer/appointments").with(as(consumer, "consumer")))
                .andExpect(status().isOk()).andExpect(jsonPath("$[0].id").value(id));
        mvc.perform(get("/api/v1/consumer/appointments").with(as("other-" + UUID.randomUUID(), "consumer")))
                .andExpect(status().isOk()).andExpect(jsonPath("$").isEmpty());
        mvc.perform(get("/api/v1/partner/appointments").with(as(s.bizA(), "business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$[0].id").value(id));
        mvc.perform(get("/api/v1/partner/appointments").with(as(s.bizB(), "business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$").isEmpty());
    }

    @Test
    void crossTenantAndWrongRoleActionsAreRejected() throws Exception {
        Scenario s = scenario(true);
        String id = createAppointment("consumer-1", "cross-key-01", s, null, slot(futureDate(), "10:00")).get("id").asString();

        String detail = "/api/v1/consumer/appointments/" + id;
        mvc.perform(get(detail).with(as("another-consumer", "consumer")))
                .andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("appointment_not_found"));
        mvc.perform(post(detail + "/cancel").with(as("another-consumer", "consumer")))
                .andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("appointment_not_found"));
        mvc.perform(get(detail).with(as("consumer-1", "consumer")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("pending"));
        mvc.perform(post("/api/v1/partner/appointments/" + id + "/confirm").with(as(s.bizB(), "business")))
                .andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("appointment_not_found"));
        mvc.perform(post("/api/v1/partner/appointments/" + id + "/confirm").with(as("consumer-1", "consumer")))
                .andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/pro/appointments").with(as("pro-unlinked-" + UUID.randomUUID(), "pro")))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("not_a_specialist"));
        mvc.perform(post("/api/v1/partner/appointments/" + id + "/no-show").with(as(s.bizA(), "business")))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("invalid_state"));
    }
}
