package com.zangar.beauty;

import static org.hamcrest.Matchers.containsString;
import static org.hamcrest.Matchers.not;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import io.micrometer.core.instrument.simple.SimpleMeterRegistry;
import java.util.Map;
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

/** Beauty push: device ownership, audiences, opt-out, worker payload and invalid-token cleanup. */
@SpringBootTest
@AutoConfigureMockMvc
class PushApiTest extends IntegrationBase {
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
        jdbc.sql("DELETE FROM notification_device").update();
        jdbc.sql("DELETE FROM notification_preference").update();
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

    private static JwtRequestPostProcessor app(String subject, String role, String app) {
        return jwt().jwt(j -> j.subject(subject).claim("azp", "zangar-" + app))
                .authorities(new SimpleGrantedAuthority("ROLE_" + role));
    }

    private static final String TOKEN_A = "token-aaaaaaaaaaaaaaaaaaaaaaaaaaaaaa";
    private static final String TOKEN_B = "token-bbbbbbbbbbbbbbbbbbbbbbbbbbbbbb";

    private void register(JwtRequestPostProcessor who, String app, UUID installation, String token) throws Exception {
        mvc.perform(put("/api/v1/notifications/devices").with(who).contentType("application/json")
                        .content("{\"app\":\"" + app + "\",\"installationId\":\"" + installation
                                + "\",\"platform\":\"android\",\"token\":\"" + token + "\",\"locale\":\"ru\"}"))
                .andExpect(status().isNoContent());
    }

    private long outbox(String subject) {
        return jdbc.sql("SELECT count(*) FROM notification_outbox WHERE subject = :s").param("s", subject).query(Long.class).single();
    }

    private static final class FakeProvider implements com.zangar.beauty.notifications.domain.PushProvider {
        final java.util.List<Map<String, String>> sent = new java.util.ArrayList<>();
        Result next = Result.SENT;
        @Override public Result send(String token, String locale, Map<String, String> data) { sent.add(data); return next; }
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
    void registrationRequiresMatchingClientAndRebindingRemovesPreviousOwner() throws Exception {
        Scenario s = scenario();
        UUID install = UUID.randomUUID();
        mvc.perform(put("/api/v1/notifications/devices").with(app("consumer-1", "consumer", "business")).contentType("application/json")
                        .content("{\"app\":\"client\",\"installationId\":\"" + install + "\",\"platform\":\"android\",\"token\":\"" + TOKEN_A + "\",\"locale\":\"ru\"}"))
                .andExpect(status().isForbidden());
        mvc.perform(put("/api/v1/notifications/devices").with(app("unlinked", "business", "business")).contentType("application/json")
                        .content("{\"app\":\"business\",\"installationId\":\"" + install + "\",\"platform\":\"android\",\"token\":\"" + TOKEN_A + "\",\"locale\":\"ru\"}"))
                .andExpect(status().isForbidden());
        register(app("consumer-1", "consumer", "client"), "client", install, TOKEN_A);
        register(app("consumer-2", "consumer", "client"), "client", install, TOKEN_A);
        assertThat(jdbc.sql("SELECT subject FROM notification_device").query(String.class).list()).containsExactly("consumer-2");
        mvc.perform(delete("/api/v1/notifications/devices").with(app("consumer-1", "consumer", "client"))
                        .param("app", "client").param("installationId", install.toString()))
                .andExpect(status().isNoContent());
        assertThat(jdbc.sql("SELECT count(*) FROM notification_device").query(Long.class).single()).isEqualTo(1L);
        mvc.perform(delete("/api/v1/notifications/devices").with(app("consumer-2", "consumer", "client"))
                        .param("app", "client").param("installationId", install.toString()))
                .andExpect(status().isNoContent());
        assertThat(jdbc.sql("SELECT count(*) FROM notification_device").query(Long.class).single()).isZero();
    }

    @Test
    void eventsQueueOnlyForTheRightAudienceAndRespectOptOut() throws Exception {
        Scenario s = scenario();
        register(app("consumer-1", "consumer", "client"), "client", UUID.randomUUID(), TOKEN_A);
        register(app("consumer-2", "consumer", "client"), "client", UUID.randomUUID(), TOKEN_B);
        register(app(s.bizA(), "business", "business"), "business", UUID.randomUUID(), "token-cccccccccccccccccccccccccccccc");
        register(app(s.bizB(), "business", "business"), "business", UUID.randomUUID(), "token-dddddddddddddddddddddddddddddd");
        String id = createAppointment(s, "consumer-1", "push-key-01", s.specialistA());
        // create: actor is the consumer, so only the owning salon is told.
        assertThat(outbox("consumer-1")).isZero();
        assertThat(outbox(s.bizA())).isEqualTo(1L);
        assertThat(outbox(s.bizB())).isZero();
        mvc.perform(post("/api/v1/partner/appointments/" + id + "/confirm").with(as(s.bizA(), "business"))).andExpect(status().isOk());
        assertThat(outbox("consumer-1")).isEqualTo(1L);
        assertThat(outbox("consumer-2")).isZero();
        assertThat(outbox(s.bizA())).isEqualTo(1L);
        mvc.perform(put("/api/v1/notifications/preferences").param("app", "client").with(app("consumer-1", "consumer", "client"))
                        .contentType("application/json").content("{\"pushEnabled\":false}")).andExpect(status().isOk());
        mvc.perform(post("/api/v1/pro/appointments/" + id + "/accept").with(as(s.proA(), "pro"))).andExpect(status().isOk());
        assertThat(outbox("consumer-1")).isEqualTo(1L); // opted out: nothing new queued
    }

    @Test
    void workerSendsPrivacyMinimalPayloadAndDropsInvalidTokens() throws Exception {
        Scenario s = scenario();
        register(app("consumer-1", "consumer", "client"), "client", UUID.randomUUID(), TOKEN_A);
        String id = createAppointment(s, "consumer-1", "push-key-02", s.specialistA());
        mvc.perform(post("/api/v1/partner/appointments/" + id + "/confirm").with(as(s.bizA(), "business"))).andExpect(status().isOk());
        var provider = new FakeProvider();
        var worker = new com.zangar.beauty.notifications.infrastructure.PushWorker(jdbc, provider, new SimpleMeterRegistry());
        assertThat(worker.deliverOne()).isTrue();
        assertThat(worker.deliverOne()).isFalse();
        assertThat(provider.sent).hasSize(1);
        Map<String, String> data = provider.sent.get(0);
        assertThat(data).containsEntry("domain", "beauty").containsEntry("action", "confirm").containsEntry("app", "client")
                .containsEntry("targetId", id).containsOnlyKeys("app", "domain", "action", "eventId", "targetId");
        assertThat(jdbc.sql("SELECT status FROM notification_outbox").query(String.class).single()).isEqualTo("accepted");

        provider.next = com.zangar.beauty.notifications.domain.PushProvider.Result.INVALID;
        jdbc.sql("UPDATE notification_outbox SET status='queued', attempts=0, due_at=now()").update();
        while (worker.deliverOne()) { }
        assertThat(jdbc.sql("SELECT count(*) FROM notification_device").query(Long.class).single()).isZero();
    }

    /** device_id has no foreign key (ADR-024): a delivery left behind by a removed device is deleted, never sent. */
    @Test
    void aDeliveryWithoutItsDeviceIsDeletedNotSent() throws Exception {
        Scenario s = scenario();
        register(app(s.bizA(), "business", "business"), "business", UUID.randomUUID(), TOKEN_A);
        createAppointment(s, "consumer-1", "orphan-key-1", s.specialistA());
        jdbc.sql("UPDATE notification_outbox SET device_id = :d, due_at = '-infinity'").param("d", UUID.randomUUID()).update();
        long queued = jdbc.sql("SELECT count(*) FROM notification_outbox").query(Long.class).single();
        assertThat(queued).isPositive();
        var provider = new FakeProvider();
        var worker = new com.zangar.beauty.notifications.infrastructure.PushWorker(jdbc, provider, new SimpleMeterRegistry());
        for (int i = 0; i < 10 && worker.deliverOne(); i++) {
            // Drain the queue.
        }
        assertThat(provider.sent).isEmpty();
        assertThat(jdbc.sql("SELECT count(*) FROM notification_outbox").query(Long.class).single()).isZero();
    }
}
