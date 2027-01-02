package com.zangar.homeservices;

import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.builder.SpringApplicationBuilder;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.context.annotation.Primary;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import tools.jackson.databind.JsonNode;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;

/**
 * Chat under concurrent senders across two instances: the client is connected to one, the specialist to the other.
 * Run on demand with ZANGAR_CHAT_LOAD=1; the figures describe the machine that ran it, not DEV.
 */
@EnabledIfEnvironmentVariable(named = "ZANGAR_CHAT_LOAD", matches = "1")
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@AutoConfigureMockMvc
@Import(OrderChatLoadTest.Tokens.class)
class OrderChatLoadTest extends IntegrationBase {
    @TestConfiguration
    static class Tokens {
        @Bean @Primary JwtDecoder probeDecoder() { return StompProbe.decoder(); }
    }

    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    private static final int CHATS = 10;
    private static final int MESSAGES = 18;

    @Autowired MockMvc mvc;
    @LocalServerPort int port;

    @Test void everyMessageReachesTheOtherInstance() throws Exception {
        try (var second = new SpringApplicationBuilder(Application.class, Tokens.class).properties("server.port=0").run(
                "--DB_URL=" + dbUrl(), "--DB_USER=" + dbUser(), "--DB_PASSWORD=" + dbPassword(),
                "--OIDC_ISSUER=https://issuer.test", "--OIDC_AUDIENCE=zangar-api", "--OIDC_JWK_SET_URI=http://localhost:9/jwks",
                "--spring.main.allow-bean-definition-overriding=true", "--spring.datasource.hikari.minimum-idle=0")) {
            int other = Integer.parseInt(second.getEnvironment().getProperty("local.server.port"));
            List<JobFlow.Job> jobs = new ArrayList<>();
            for (int i = 0; i < CHATS; i++) jobs.add(new JobFlow(mvc).jobAtArrived(3 + i));
            List<Long> millis = new ArrayList<>();
            long started = System.nanoTime();
            try (var pool = Executors.newFixedThreadPool(CHATS)) {
                List<Future<List<Long>>> runs = new ArrayList<>();
                for (JobFlow.Job job : jobs) runs.add(pool.submit(() -> converse(job, other)));
                for (var run : runs) millis.addAll(run.get());
            }
            double seconds = (System.nanoTime() - started) / 1e9;
            millis.sort(null);
            assertThat(millis).hasSize(CHATS * MESSAGES);
            System.out.printf("CHAT_LOAD chats=%d messages=%d seconds=%.1f p50=%dms p95=%dms max=%dms%n", CHATS, millis.size(),
                    seconds, millis.get(millis.size() / 2), millis.get(millis.size() * 95 / 100), millis.getLast());
        }
    }

    /** Time from the client's send request to the specialist's signal, for each message. */
    private List<Long> converse(JobFlow.Job job, int specialistPort) throws Exception {
        List<Long> millis = new ArrayList<>();
        try (var specialist = StompProbe.live(specialistPort, StompProbe.token(job.pro(), "pro", "pro"))) {
            for (int i = 0; i < MESSAGES; i++) {
                long sent = System.nanoTime();
                mvc.perform(post("/api/v1/booking-requests/" + job.id() + "/chat/messages")
                        .with(BookingApiTest.as(job.client(), "consumer")).contentType("application/json")
                        .content("{\"clientMessageId\":\"" + UUID.randomUUID() + "\",\"body\":\"m\"}"));
                JsonNode signal = next(specialist, job.id());
                assertThat(signal).as("message %d of %s", i, job.id()).isNotNull();
                millis.add((System.nanoTime() - sent) / 1_000_000);
            }
        }
        return millis;
    }

    private static JsonNode next(StompProbe probe, UUID booking) throws InterruptedException {
        for (JsonNode n = probe.next("chat"); n != null; n = probe.next("chat")) {
            if ("message_created".equals(n.get("action").asString()) && booking.toString().equals(n.get("bookingId").asString())) {
                return n;
            }
        }
        return null;
    }
}
