package com.zangar.beauty;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.sun.net.httpserver.HttpServer;
import com.zangar.beauty.clientcontact.domain.ClientContact;
import com.zangar.beauty.clientcontact.application.ContactErasure;
import java.io.IOException;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import tools.jackson.databind.JsonNode;

/** The salon side sees name and masked phone of its bookings; nobody else does, and they can be erased. */
class ClientContactApiTest extends BookingTestBase {
    private static final HttpServer IDENTITY = identity();

    private static HttpServer identity() {
        try {
            HttpServer server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
            server.createContext("/userinfo", exchange -> {
                String subject = exchange.getRequestHeaders().getFirst("Authorization").endsWith("other")
                        ? "someone-else" : "client-1";
                byte[] body = ("{\"sub\":\"" + subject + "\",\"given_name\":\"Aru\",\"family_name\":\"Sen\","
                        + "\"phone_number\":\"+77011234567\",\"phone_number_verified\":true}")
                        .getBytes(StandardCharsets.UTF_8);
                exchange.sendResponseHeaders(200, body.length);
                exchange.getResponseBody().write(body);
                exchange.close();
            });
            server.start();
            return server;
        } catch (IOException e) {
            throw new IllegalStateException(e);
        }
    }

    @DynamicPropertySource
    static void userinfo(DynamicPropertyRegistry r) {
        r.add("zangar.client-contact.userinfo-url",
                () -> "http://127.0.0.1:" + IDENTITY.getAddress().getPort() + "/userinfo");
    }

    @Autowired ContactErasure erasure;

    private String bookWithConsent(String service, String time, String token) throws Exception {
        var request = post("/api/v1/consumer/appointments")
                .with(jwt().jwt(j -> j.subject("client-1").tokenValue(token).claim("scope", "openid zangar-profile zangar-phone"))
                        .authorities(new SimpleGrantedAuthority("ROLE_consumer")))
                .header("Idempotency-Key", UUID.randomUUID().toString())
                .contentType("application/json")
                .content("{\"serviceId\":\"" + service + "\",\"slotStart\":\"" + slot(time) + "\"}");
        JsonNode created = body(mvc.perform(request).andExpect(status().isCreated()).andReturn());
        assertThat(created.get("clientName").isNull()).isTrue();
        return created.get("id").asString();
    }

    @Test
    void onlyTheSalonAndItsAssignedSpecialistSeeWhoTheyServe() throws Exception {
        Salon salon = salon("Contact");
        Salon other = salon("Stranger");
        String master = specialist(salon, "Ada");
        String service = service(salon, "Cut", 5000, 60, 0);
        jdbc.sql("UPDATE specialist SET subject = 'pro-contact' WHERE id = CAST(:id AS uuid)").param("id", master).update();
        String id = bookWithConsent(service, "10:00", "mine");
        String path = "/api/v1/partner/appointments/" + id;

        JsonNode seen = ok(get(path).with(as(salon.biz(), "business")));
        assertThat(seen.get("clientName").asString()).isEqualTo("Aru Sen");
        assertThat(seen.get("clientPhoneMasked").asString()).isEqualTo("+7 *** *** 45 67");
        assertThat(seen.get("clientContactSource").asString()).isEqualTo("account");
        mvc.perform(get(path).with(as(other.biz(), "business"))).andExpect(status().isNotFound());
        mvc.perform(get("/api/v1/pro/appointments/" + id).with(as("pro-contact", "pro"))).andExpect(status().isNotFound());
        ok(post(path + "/confirm").with(as(salon.biz(), "business")).contentType("application/json")
                .content("{\"specialistId\":\"" + master + "\"}"));
        assertThat(ok(get("/api/v1/pro/appointments").with(as("pro-contact", "pro"))).get(0).get("clientName").asString())
                .isEqualTo("Aru Sen");
        assertThat(ok(get("/api/v1/consumer/appointments/" + id).with(as("client-1", "consumer"))).get("clientName").isNull())
                .isTrue();
        assertThat(ok(get("/api/v1/control/appointments/" + id).with(control())).toString()).doesNotContain("Aru");
        assertThat(jdbc.sql("SELECT count(*) FROM appointment_request a WHERE a::text LIKE '%7011234567%'")
                .query(Long.class).single()).isZero();

        mvc.perform(delete("/api/v1/consumer/client-contact").with(as("client-1", "consumer")))
                .andExpect(status().isNoContent());
        assertThat(ok(get(path).with(as(salon.biz(), "business"))).get("clientName").isNull()).isTrue();
    }

    @Test
    void aForeignAnswerIsIgnoredAndCancelledOrOldVisitsLoseTheContact() throws Exception {
        Salon salon = salon("Retention");
        specialist(salon, "Ada");
        String service = service(salon, "Cut", 5000, 60, 0);
        String foreign = bookWithConsent(service, "10:00", "other");
        assertThat(ok(get("/api/v1/partner/appointments/" + foreign).with(as(salon.biz(), "business")))
                .get("clientName").isNull()).isTrue();

        String id = bookWithConsent(service, "12:00", "mine");
        ok(post("/api/v1/partner/appointments/" + id + "/decline").with(as(salon.biz(), "business")));
        assertThat(ok(get("/api/v1/partner/appointments/" + id).with(as(salon.biz(), "business")))
                .get("clientName").isNull()).isTrue();
        jdbc.sql("UPDATE appointment_request SET slot_start = now() - interval '100 days', "
                + "slot_end = now() - interval '100 days' + interval '1 hour' WHERE id = CAST(:id AS uuid)")
                .param("id", id).update();
        erasure.eraseExpired();
        assertThat(jdbc.sql("SELECT client_contact_source FROM appointment_request WHERE id = CAST(:id AS uuid)")
                .param("id", id).query(String.class).optional()).isEmpty();
    }

    @Test
    void masking() {
        assertThat(ClientContact.mask("+7 (701) 123-45-67")).isEqualTo("+7 *** *** 45 67");
        assertThat(ClientContact.mask("123")).isNull();
        assertThat(ClientContact.mask("call me")).isNull();
        assertThat(ClientContact.of("Aru", "+77011234567", "salon").toString()).doesNotContain("Aru", "45");
    }
}
