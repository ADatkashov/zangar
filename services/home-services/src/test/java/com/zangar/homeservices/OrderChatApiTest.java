package com.zangar.homeservices;

import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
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
import org.springframework.test.web.servlet.request.RequestPostProcessor;
import tools.jackson.databind.JsonNode;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;

/** The order chat of the client and the specialist: who reads, who writes, when, and who hears about it. */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT,
        properties = {"zangar.realtime.viewer-ttl=PT0S", "zangar.control.bootstrap-super-admins=ctl"})
@AutoConfigureMockMvc
@Import(OrderChatApiTest.Tokens.class)
class OrderChatApiTest extends IntegrationBase {
    @TestConfiguration
    static class Tokens {
        @Bean @Primary JwtDecoder probeDecoder() { return StompProbe.decoder(); }
    }

    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;
    @LocalServerPort int port;

    private JobFlow.Job job(int day) throws Exception { return new JobFlow(mvc).jobAtArrived(day); }

    private static String client(JobFlow.Job job) { return "/api/v1/booking-requests/" + job.id() + "/chat"; }
    private static String pro(JobFlow.Job job) { return "/api/v1/pro/jobs/" + job.id() + "/chat"; }
    private static String business(JobFlow.Job job) { return "/api/v1/partner/booking-requests/" + job.id() + "/chat"; }
    private static String control(JobFlow.Job job) { return "/api/v1/control/orders/" + job.id() + "/chat"; }

    private int send(String path, RequestPostProcessor who, UUID id, String body) throws Exception {
        return mvc.perform(post(path + "/messages").with(who).contentType("application/json")
                .content("{\"clientMessageId\":\"" + id + "\",\"body\":\"" + body + "\"}")).andReturn().getResponse().getStatus();
    }

    private int read(String path, RequestPostProcessor who, long seq) throws Exception {
        return mvc.perform(put(path + "/receipts").with(who).contentType("application/json").content("{\"read\":" + seq + "}"))
                .andReturn().getResponse().getStatus();
    }

    private int statusOf(String path, RequestPostProcessor who) throws Exception {
        return mvc.perform(get(path).with(who)).andReturn().getResponse().getStatus();
    }

    private JsonNode chat(String path, RequestPostProcessor who) throws Exception {
        var response = mvc.perform(get(path).with(who)).andReturn().getResponse();
        assertThat(response.getStatus()).as(path).isEqualTo(200);
        return BookingApiTest.JSON.readTree(response.getContentAsString(java.nio.charset.StandardCharsets.UTF_8));
    }

    private static RequestPostProcessor consumer(JobFlow.Job job) { return BookingApiTest.as(job.client(), "consumer"); }
    private static RequestPostProcessor specialist(JobFlow.Job job) { return BookingApiTest.as(job.pro(), "pro"); }

    @Test void bothSidesTalkAndSeeWhatWasRead() throws Exception {
        JobFlow.Job job = job(3);
        UUID first = UUID.randomUUID();
        assertThat(send(client(job), consumer(job), first, "Подъезд второй")).isEqualTo(201);
        assertThat(send(client(job), consumer(job), first, "Подъезд второй")).as("retry").isEqualTo(200);
        assertThat(send(pro(job), specialist(job), UUID.randomUUID(), "Уже поднимаюсь")).isEqualTo(201);

        JsonNode mine = chat(client(job), consumer(job));
        assertThat(mine.get("messages").size()).isEqualTo(2);
        assertThat(mine.get("messages").get(0).get("body").asString()).isEqualTo("Подъезд второй");
        assertThat(mine.get("canPost").asBoolean()).isTrue();
        assertThat(mine.get("unread").asInt()).isEqualTo(1);
        assertThat(mine.get("readUpTo").asLong()).isZero();

        long last = mine.get("messages").get(1).get("seq").asLong();
        assertThat(read(client(job), consumer(job), last + 1000)).isEqualTo(204);
        assertThat(chat(client(job), consumer(job)).get("unread").asInt()).isZero();
        // The specialist sees the client's marks, clamped to what exists.
        assertThat(chat(pro(job), specialist(job)).get("deliveredUpTo").asLong()).isEqualTo(last);
        assertThat(chat(pro(job), specialist(job)).get("readUpTo").asLong()).isEqualTo(last);
    }

    @Test void theOrderListCountsUnreadSpecialistMessages() throws Exception {
        JobFlow.Job job = job(12);
        assertThat(unreadOnCard(job)).isZero();
        assertThat(send(client(job), consumer(job), UUID.randomUUID(), "мой вопрос")).isEqualTo(201);
        assertThat(send(pro(job), specialist(job), UUID.randomUUID(), "раз")).isEqualTo(201);
        assertThat(send(pro(job), specialist(job), UUID.randomUUID(), "два")).isEqualTo(201);
        assertThat(unreadOnCard(job)).isEqualTo(2);
        assertThat(read(client(job), consumer(job), chat(client(job), consumer(job)).get("messages").get(1).get("seq").asLong())).isEqualTo(204);
        assertThat(unreadOnCard(job)).isEqualTo(1);
    }

    private int unreadOnCard(JobFlow.Job job) throws Exception {
        return chat("/api/v1/me/orders", consumer(job)).get("items").get(0).get("unreadChatMessages").asInt();
    }

    @Test void onlyTheOrdersOwnPartiesGetIn() throws Exception {
        JobFlow.Job job = job(4), other = job(5);
        assertThat(send(client(job), consumer(job), UUID.randomUUID(), "привет")).isEqualTo(201);

        var stranger = BookingApiTest.as("c-stranger", "consumer");
        assertThat(statusOf(client(job), stranger)).isEqualTo(404);
        assertThat(send(client(job), stranger, UUID.randomUUID(), "чужой")).isEqualTo(404);
        assertThat(read(client(job), stranger, 1)).isEqualTo(404);
        assertThat(statusOf(pro(job), specialist(other))).isEqualTo(404);
        assertThat(send(pro(job), specialist(other), UUID.randomUUID(), "чужой")).isEqualTo(404);
        assertThat(statusOf(business(job), BookingApiTest.as(other.business(), "business"))).isEqualTo(404);
        assertThat(statusOf(client(job), specialist(job))).as("wrong role").isEqualTo(403);

        // The company takes no part: there is no partner route at all.
        assertThat(statusOf(business(job), BookingApiTest.as(job.business(), "business"))).isEqualTo(404);
        assertThat(statusOf(control(job), consumer(job))).isEqualTo(403);
        assertThat(send(client(other), consumer(other), UUID.randomUUID(), "другой заказ")).isEqualTo(201);
        assertThat(chat(client(job), consumer(job)).get("messages").size()).isEqualTo(1);
    }

    @Test void controlReadsOnlyUnderACaseWithItsOwnPermissionAndEveryReadIsAudited() throws Exception {
        JobFlow.Job job = job(10);
        assertThat(send(client(job), consumer(job), UUID.randomUUID(), "привет")).isEqualTo(201);
        assertThat(statusOf(control(job), BookingApiTest.control())).as("no case").isEqualTo(403);
        jdbc.sql("INSERT INTO support_request (id, owner_subject, category, message, booking_id) VALUES (:i, :s, 'order', 'вопрос по заказу', :b)")
                .param("i", UUID.randomUUID()).param("s", job.client()).param("b", job.id()).update();
        assertThat(statusOf(control(job), BookingApiTest.as("no-rights", "control"))).isEqualTo(403);
        JsonNode seen = chat(control(job), BookingApiTest.control());
        assertThat(seen.get("messages").size()).isEqualTo(1);
        assertThat(seen.get("canPost").asBoolean()).isFalse();
        assertThat(jdbc.sql("SELECT count(*) FROM control_audit_log WHERE action = 'order.chat_read' AND target_id = :b")
                .param("b", job.id().toString()).query(Integer.class).single()).isEqualTo(1);
    }

    @Test void historyIsPagedAndAFloodIsStopped() throws Exception {
        JobFlow.Job job = job(11);
        for (int i = 0; i < 20; i++) assertThat(send(client(job), consumer(job), UUID.randomUUID(), "m" + i)).isEqualTo(201);
        assertThat(send(client(job), consumer(job), UUID.randomUUID(), "m20")).isEqualTo(429);
        JsonNode latest = chat(client(job) + "?limit=5", consumer(job));
        assertThat(latest.get("hasMore").asBoolean()).isTrue();
        assertThat(latest.get("messages").get(4).get("body").asString()).isEqualTo("m19");
        long oldest = latest.get("messages").get(0).get("seq").asLong();
        JsonNode earlier = chat(client(job) + "?limit=50&before=" + oldest, consumer(job));
        assertThat(earlier.get("messages").size()).isEqualTo(15);
        assertThat(earlier.get("hasMore").asBoolean()).isFalse();
        JsonNode newer = chat(client(job) + "?limit=3&after=" + oldest, consumer(job));
        assertThat(newer.get("messages").get(0).get("body").asString()).isEqualTo("m16");
        assertThat(newer.get("hasMore").asBoolean()).isTrue();
    }

    @Test void theChatClosesWithTheOrderAndAReplacementStartsClean() throws Exception {
        JobFlow.Job job = job(6), other = job(7);
        assertThat(send(client(job), consumer(job), UUID.randomUUID(), "старому мастеру")).isEqualTo(201);
        jdbc.sql("UPDATE booking_request SET specialist_id = (SELECT specialist_id FROM booking_request WHERE id = :o) WHERE id = :id")
                .param("o", other.id()).param("id", job.id()).update();
        assertThat(statusOf(pro(job), specialist(job))).as("replaced specialist").isEqualTo(404);
        assertThat(chat(pro(job), specialist(other)).get("messages").size()).isZero();
        assertThat(chat(client(job), consumer(job)).get("messages").size()).isEqualTo(1);
        // The newcomer cannot mark the predecessor's thread as read, and the client is told where their markers start.
        assertThat(read(pro(job), specialist(other), 999_999)).isEqualTo(204);
        JsonNode afterSwap = chat(client(job), consumer(job));
        assertThat(afterSwap.get("readUpTo").asLong()).isZero();
        assertThat(afterSwap.get("markersFrom").asLong()).isGreaterThan(afterSwap.get("messages").get(0).get("seq").asLong());

        jdbc.sql("UPDATE booking_request SET status = 'completed' WHERE id = :id").param("id", job.id()).update();
        assertThat(chat(client(job), consumer(job)).get("canPost").asBoolean()).isFalse();
        assertThat(send(client(job), consumer(job), UUID.randomUUID(), "поздно")).isEqualTo(409);
        assertThat(chat(client(job), consumer(job)).get("closedReason").asString()).isEqualTo("completed");
        jdbc.sql("UPDATE booking_request SET status = 'cancelled' WHERE id = :id").param("id", other.id()).update();
        assertThat(chat(client(other), consumer(other)).get("closedReason").asString()).isEqualTo("cancelled");
    }

    @Test void emptyAndOversizedMessagesAreRefused() throws Exception {
        JobFlow.Job job = job(8);
        assertThat(send(client(job), consumer(job), UUID.randomUUID(), "   ")).isIn(400, 422);
        assertThat(send(client(job), consumer(job), UUID.randomUUID(), "\\u2003")).isEqualTo(400);
        assertThat(send(client(job), consumer(job), UUID.randomUUID(), "я".repeat(1001))).isIn(400, 422);
    }

    @Test void aMessageSignalsBothSidesAndPushesOnlyTheOtherWithoutTheText() throws Exception {
        JobFlow.Job job = job(9);
        jdbc.sql("INSERT INTO notification_device(id,subject,app,installation_id,token,locale) VALUES (:i,:s,'pro',:i,:t,'ru'),(:i2,:c,'client',:i2,:t2,'ru')")
                .param("i", UUID.randomUUID()).param("s", job.pro()).param("t", "tok-" + UUID.randomUUID())
                .param("i2", UUID.randomUUID()).param("c", job.client()).param("t2", "tok-" + UUID.randomUUID()).update();
        try (var mine = StompProbe.live(port, StompProbe.token(job.client(), "client", "consumer"));
             var master = StompProbe.live(port, StompProbe.token(job.pro(), "pro", "pro"));
             var stranger = StompProbe.live(port, StompProbe.token("c-stranger", "client", "consumer"))) {
            assertThat(send(client(job), consumer(job), UUID.randomUUID(), "секретный код 4821")).isEqualTo(201);
            for (var probe : java.util.List.of(mine, master)) {
                JsonNode signal = probe.next("chat");
                assertThat(signal).isNotNull();
                assertThat(signal.get("action").asString()).isEqualTo("message_created");
                assertThat(signal.toString()).doesNotContain("4821");
            }
            assertThat(stranger.silentAbout(job.id().toString())).isTrue();
        }
        assertThat(jdbc.sql("SELECT app FROM notification_outbox WHERE action='order_message' AND booking_id=:b")
                .param("b", job.id()).query(String.class).list()).containsExactly("pro");
    }
}
