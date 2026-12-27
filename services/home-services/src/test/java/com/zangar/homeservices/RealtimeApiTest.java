package com.zangar.homeservices;

import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.builder.SpringApplicationBuilder;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.context.annotation.Primary;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.transaction.support.TransactionTemplate;
import tools.jackson.databind.JsonNode;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** Realtime end to end on a real port and PostgreSQL: delivery, isolation, frame rules, replay, scale-out, location. */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT,
        properties = {"zangar.realtime.viewer-ttl=PT0S", "zangar.realtime.sweep-interval=PT1S", "zangar.control.bootstrap-super-admins=ctl"})
@AutoConfigureMockMvc
@Import(RealtimeApiTest.Tokens.class)
@org.junit.jupiter.api.extension.ExtendWith(org.springframework.boot.test.system.OutputCaptureExtension.class)
class RealtimeApiTest extends IntegrationBase {
    @TestConfiguration
    static class Tokens {
        @Bean @Primary JwtDecoder probeDecoder() { return StompProbe.decoder(); }
    }

    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    @Autowired io.micrometer.core.instrument.MeterRegistry meters;
    @Autowired JdbcClient jdbc;
    @Autowired TransactionTemplate tx;
    @LocalServerPort int port;

    private JobFlow.Job job(int day) throws Exception { return new JobFlow(mvc).jobAtArrived(day); }

    /** A company with one order still pending. */
    private JobFlow.Job pendingAfterArrived(JobFlow.Job done, String client) throws Exception {
        UUID offer = jdbc.sql("SELECT offer_id FROM booking_request WHERE id = :id").param("id", done.id()).query(UUID.class).single();
        String body = mvc.perform(post("/api/v1/booking-requests").with(BookingApiTest.as(client, "consumer"))
                        .header("Idempotency-Key", "k-" + BookingApiTest.uid()).contentType("application/json")
                        .content("""
                                {"serviceId":"%s","slot":"%s","street":"ул. Абая 1","apartment":"1"}"""
                                .formatted(offer, BookingApiTest.slot(9, 11))))
                .andExpect(status().isCreated()).andReturn().getResponse().getContentAsString();
        return new JobFlow.Job(done.business(), done.pro(), client, UUID.fromString(BookingApiTest.JSON.readTree(body).get("id").asString()));
    }

    private JsonNode replay(String subject, String app, String role, String cursor) throws Exception {
        var request = get("/api/v1/realtime/events").with(as(subject, app, role));
        if (cursor != null) request.param("cursor", cursor);
        return BookingApiTest.JSON.readTree(mvc.perform(request).andExpect(status().isOk()).andReturn().getResponse().getContentAsString());
    }

    private static org.springframework.test.web.servlet.request.RequestPostProcessor as(String subject, String app, String role) {
        return jwt().jwt(j -> j.subject(subject).claim("azp", "zangar-" + app))
                .authorities(new org.springframework.security.core.authority.SimpleGrantedAuthority("ROLE_" + role));
    }

    private static boolean mentions(JsonNode page, UUID id) {
        for (JsonNode e : page.get("events")) if (e.has("bookingId") && id.toString().equals(e.get("bookingId").asString())) return true;
        return false;
    }

    @Test void aNewOrderReachesExactlyItsParties() throws Exception {
        JobFlow.Job done = job(3), other = job(4);
        String client = "c-" + BookingApiTest.uid();
        try (var mine = StompProbe.live(port, StompProbe.token(client, "client", "consumer"));
             var business = StompProbe.live(port, StompProbe.token(done.business(), "business", "business"));
             var operator = StompProbe.live(port, StompProbe.token("ctl", "control-web", "control"));
             var stranger = StompProbe.live(port, StompProbe.token("c-stranger", "client", "consumer"));
             var rival = StompProbe.live(port, StompProbe.token(other.business(), "business", "business"));
             var pro = StompProbe.live(port, StompProbe.token(done.pro(), "pro", "pro"))) {
            JobFlow.Job order = pendingAfterArrived(done, client);
            for (var probe : List.of(mine, business, operator)) {
                JsonNode signal = probe.next("order");
                assertThat(signal).isNotNull();
                assertThat(signal.get("bookingId").asString()).isEqualTo(order.id().toString());
                assertThat(signal.get("action").asString()).isEqualTo("create");
                // Signals carry keys only: nothing about the person or the address.
                assertThat(signal.toString()).doesNotContain(client, "Абая", order.business());
            }
            for (var probe : List.of(stranger, rival, pro)) assertThat(probe.silentAbout(order.id().toString())).isTrue();
        }
    }

    @Test void assignmentAndStatusChangesReachTheSpecialistAndAReassignmentTellsTheFormerOne() throws Exception {
        JobFlow.Job done = job(5);
        JobFlow.Job order = pendingAfterArrived(done, "c-" + BookingApiTest.uid());
        UUID specialist = jdbc.sql("SELECT specialist_id FROM booking_request WHERE id = :id").param("id", done.id()).query(UUID.class).single();
        try (var pro = StompProbe.live(port, StompProbe.token(done.pro(), "pro", "pro"));
             var client = StompProbe.live(port, StompProbe.token(order.client(), "client", "consumer"))) {
            mvc.perform(post("/api/v1/partner/booking-requests/" + order.id() + "/confirm").with(BookingApiTest.as(order.business(), "business"))).andExpect(status().isOk());
            assertThat(client.next("order").get("action").asString()).isIn("confirm", "changed");
            mvc.perform(post("/api/v1/partner/booking-requests/" + order.id() + "/assign").with(BookingApiTest.as(order.business(), "business"))
                    .contentType("application/json").content("{\"specialistId\":\"" + specialist + "\"}")).andExpect(status().isOk());
            assertThat(pro.next("order").get("bookingId").asString()).isEqualTo(order.id().toString());
            while (!pro.silentAbout(order.id().toString())) { /* drain the assignment */ }
            // The specialist hands the job back: they are no longer on the order, and must still hear about it.
            mvc.perform(post("/api/v1/pro/jobs/" + order.id() + "/decline").with(BookingApiTest.as(order.pro(), "pro"))
                    .contentType("application/json").content("{\"reason\":\"busy\"}")).andExpect(status().isOk());
            assertThat(pro.next("order")).isNotNull();
        }
    }

    @Test void nothingIsPublishedForARolledBackChange() throws Exception {
        JobFlow.Job order = job(6);
        try (var client = StompProbe.live(port, StompProbe.token(order.client(), "client", "consumer"))) {
            // Signals of the job just created may still be on their way to a new session.
            while (!client.silentAbout(order.id().toString())) { }
            tx.executeWithoutResult(status -> {
                jdbc.sql("INSERT INTO booking_event (booking_id, actor_role, actor_subject, action, to_status) VALUES (:id,'system','t','rolled_back','arrived')")
                        .param("id", order.id()).update();
                status.setRollbackOnly();
            });
            assertThat(client.silentAbout(order.id().toString())).isTrue();
        }
    }

    @Test void framesOutsideTheContractCloseTheSocket() throws Exception {
        try (var noToken = StompProbe.connect(port, null)) {
            assertThat(noToken.closedWith()).isIn("unauthorized", "transport");
        } catch (java.util.concurrent.ExecutionException refused) {
            // Refused before the session was established: equally closed.
        }
        for (String destination : List.of("/queue/events", "/user/someone/queue/events", "/topic/orders", "/queue/events-user123")) {
            try (var probe = StompProbe.connect(port, StompProbe.token("c-frames", "client", "consumer"))) {
                probe.subscribe(destination);
                assertThat(probe.closedWith()).as(destination).isIn("forbidden", "transport");
            }
        }
        for (String destination : List.of("/queue/events", "/user/victim/queue/events", "/app/anything")) {
            try (var victim = StompProbe.live(port, StompProbe.token("c-victim", "client", "consumer"));
                 var attacker = StompProbe.connect(port, StompProbe.token("c-frames", "client", "consumer"))) {
                attacker.send(destination, null);
                assertThat(attacker.closedWith()).as(destination).isIn("forbidden", "transport");
                assertThat(victim.silentAbout("anything")).isTrue();
            }
        }
    }

    @Test void theRoleMustMatchTheAppAndNoTokenReachesTheLog(org.springframework.boot.test.system.CapturedOutput output) throws Exception {
        for (String token : List.of(StompProbe.token("x", "client", "pro"), StompProbe.token("x", "control", "consumer"),
                StompProbe.token("x", "unknown", "consumer"))) {
            try (var probe = StompProbe.connect(port, token)) {
                assertThat(probe.closedWith()).isIn("forbidden", "transport");
            } catch (java.util.concurrent.ExecutionException refused) {
                // Closed during CONNECT.
            }
        }
        assertThat(output.getAll()).doesNotContain("Bearer ", "x;zangar-client;pro");
    }

    @Test void aSessionEndsWithItsTokenUnlessRenewedByTheSamePerson() throws Exception {
        try (var expiring = StompProbe.live(port, StompProbe.token("c-exp", "client", "consumer", 2));
             var renewed = StompProbe.live(port, StompProbe.token("c-renew", "client", "consumer", 3));
             var hijack = StompProbe.live(port, StompProbe.token("c-a", "client", "consumer"))) {
            renewed.send("/app/session.refresh", StompProbe.token("c-renew", "client", "consumer", 60));
            assertThat(expiring.closedWith()).isNotNull();
            Thread.sleep(3000);
            assertThat(renewed.closed).isNotDone();
            hijack.send("/app/session.refresh", StompProbe.token("c-b", "client", "consumer"));
            assertThat(hijack.closedWith()).isNotNull();
        }
    }

    @Test void aRemovedMemberStopsReceivingWhileStillConnected() throws Exception {
        JobFlow.Job done = job(7);
        try (var business = StompProbe.live(port, StompProbe.token(done.business(), "business", "business"))) {
            jdbc.sql("UPDATE partner_member SET subject = :gone WHERE subject = :s").param("gone", "gone-" + done.business())
                    .param("s", done.business()).update();
            JobFlow.Job order = pendingAfterArrived(done, "c-" + BookingApiTest.uid());
            assertThat(business.silentAbout(order.id().toString())).isTrue();
        }
    }

    @Test void replayReturnsMissedSignalsToTheirOwnerOnly() throws Exception {
        JobFlow.Job done = job(8);
        String client = "c-" + BookingApiTest.uid();
        String mine = replay(client, "client", "consumer", null).get("cursor").asString();
        String theirs = replay("c-other", "client", "consumer", null).get("cursor").asString();
        JobFlow.Job order = pendingAfterArrived(done, client);
        assertThat(mentions(replay(client, "client", "consumer", mine), order.id())).isTrue();
        assertThat(mentions(replay("c-other", "client", "consumer", theirs), order.id())).isFalse();
        assertThat(mentions(replay(done.business(), "business", "business", mine), order.id())).isTrue();
        var resets = meters.counter("zangar.realtime.replay", "result", "reset");
        double beforeReset = resets.count();
        assertThat(replay(client, "client", "consumer", "0.1").get("reset").asBoolean()).isTrue();
        assertThat(resets.count()).isEqualTo(beforeReset + 1);
        mvc.perform(get("/api/v1/realtime/events").param("cursor", "junk").with(as(client, "client", "consumer"))).andExpect(status().isBadRequest());
        mvc.perform(get("/api/v1/realtime/events")).andExpect(status().isUnauthorized());
        mvc.perform(get("/api/v1/control/realtime/events").with(as(client, "client", "consumer"))).andExpect(status().isForbidden());
    }

    @Test void aChangeThatCommitsAfterTheCursorWasReadIsStillReplayed() throws Exception {
        JobFlow.Job order = job(10);
        var inserted = new java.util.concurrent.CountDownLatch(1);
        var release = new java.util.concurrent.CountDownLatch(1);
        var slow = java.util.concurrent.CompletableFuture.runAsync(() -> tx.executeWithoutResult(status -> {
            jdbc.sql("INSERT INTO booking_event (booking_id, actor_role, actor_subject, action, to_status) VALUES (:id,'system','t','slow','arrived')")
                    .param("id", order.id()).update();
            inserted.countDown();
            try { release.await(); } catch (InterruptedException e) { throw new IllegalStateException(e); }
        }));
        inserted.await();
        String cursor = replay(order.client(), "client", "consumer", null).get("cursor").asString();
        release.countDown();
        slow.get();
        assertThat(replay(order.client(), "client", "consumer", cursor).get("events").toString()).contains("slow");
    }

    @Test void aSecondInstanceDeliversChangesServedByTheFirst() throws Exception {
        JobFlow.Job done = job(11);
        String client = "c-" + BookingApiTest.uid();
        try (var second = new SpringApplicationBuilder(Application.class, Tokens.class).properties("server.port=0").run(
                "--DB_URL=" + dbUrl(), "--DB_USER=" + dbUser(), "--DB_PASSWORD=" + dbPassword(),
                "--OIDC_ISSUER=https://issuer.test", "--OIDC_AUDIENCE=zangar-api", "--OIDC_JWK_SET_URI=http://localhost:9/jwks",
                "--spring.main.allow-bean-definition-overriding=true", "--spring.datasource.hikari.minimum-idle=0")) {
            int otherPort = Integer.parseInt(second.getEnvironment().getProperty("local.server.port"));
            try (var probe = StompProbe.live(otherPort, StompProbe.token(client, "client", "consumer"))) {
                JobFlow.Job order = pendingAfterArrived(done, client);
                JsonNode signal = probe.next("order");
                assertThat(signal).isNotNull();
                assertThat(signal.get("bookingId").asString()).isEqualTo(order.id().toString());
            }
        }
    }

    @Test void theLocationIsSharedOnlyOnTheWayAndOnlyWithTheOrdersParties() throws Exception {
        JobFlow.Job done = job(12);
        JobFlow.Job order = pendingAfterArrived(done, "c-" + BookingApiTest.uid());
        UUID specialist = jdbc.sql("SELECT specialist_id FROM booking_request WHERE id = :id").param("id", done.id()).query(UUID.class).single();
        String point = "{\"latitude\":43.24,\"longitude\":76.89,\"accuracyMeters\":12}";
        var pro = BookingApiTest.as(order.pro(), "pro");
        mvc.perform(post("/api/v1/partner/booking-requests/" + order.id() + "/confirm").with(BookingApiTest.as(order.business(), "business"))).andExpect(status().isOk());
        mvc.perform(post("/api/v1/partner/booking-requests/" + order.id() + "/assign").with(BookingApiTest.as(order.business(), "business"))
                .contentType("application/json").content("{\"specialistId\":\"" + specialist + "\"}")).andExpect(status().isOk());
        mvc.perform(post("/api/v1/pro/jobs/" + order.id() + "/accept").with(pro)).andExpect(status().isOk());
        mvc.perform(put("/api/v1/pro/jobs/" + order.id() + "/location").with(pro).contentType("application/json").content(point))
                .andExpect(status().isConflict());
        mvc.perform(post("/api/v1/pro/jobs/" + order.id() + "/depart").with(pro)).andExpect(status().isOk());
        try (var client = StompProbe.live(port, StompProbe.token(order.client(), "client", "consumer"))) {
            mvc.perform(put("/api/v1/pro/jobs/" + order.id() + "/location").with(pro).contentType("application/json").content(point))
                    .andExpect(status().isNoContent());
            assertThat(client.next("location").get("bookingId").asString()).isEqualTo(order.id().toString());
            // Turning it off is announced, so an open map does not keep showing the last point.
            mvc.perform(delete("/api/v1/pro/jobs/" + order.id() + "/location").with(pro)).andExpect(status().isNoContent());
            assertThat(client.next("location").get("action").asString()).isEqualTo("stopped");
        }
        mvc.perform(put("/api/v1/pro/jobs/" + order.id() + "/location").with(pro).contentType("application/json").content(point))
                .andExpect(status().isNoContent());
        String url = "/api/v1/booking-requests/" + order.id() + "/master-location";
        assertThat(mvc.perform(get(url).with(BookingApiTest.as(order.client(), "consumer"))).andReturn().getResponse().getContentAsString())
                .contains("\"sharing\":true", "43.24");
        mvc.perform(get(url).with(BookingApiTest.as("c-stranger", "consumer"))).andExpect(status().isNotFound());
        mvc.perform(put("/api/v1/pro/jobs/" + order.id() + "/location").with(BookingApiTest.as("pro-stranger", "pro")).contentType("application/json").content(point))
                .andExpect(status().isForbidden());
        mvc.perform(put("/api/v1/pro/jobs/" + order.id() + "/location").with(pro).contentType("application/json").content(point))
                .andExpect(status().isNoContent());
        mvc.perform(post("/api/v1/pro/jobs/" + order.id() + "/arrive").with(pro)).andExpect(status().isOk());
        assertThat(jdbc.sql("SELECT count(*) FROM specialist_location WHERE booking_id = :id").param("id", order.id()).query(Long.class).single())
                .isZero();
    }
}
