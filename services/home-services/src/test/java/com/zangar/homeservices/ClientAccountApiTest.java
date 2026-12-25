package com.zangar.homeservices;

import com.zangar.homeservices.account.infrastructure.IdentityAdminClient;
import com.zangar.homeservices.media.domain.PhotoStorage;
import com.zangar.homeservices.web.ApiException;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.ApplicationContext;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Primary;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;
import tools.jackson.databind.JsonNode;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** Client profile and settings: phone, avatar, own reviews, account deletion requests (sweeper off by default). */
@SpringBootTest
@AutoConfigureMockMvc
class ClientAccountApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); r.add("zangar.photos.provider", () -> "fake"); }

    static final Set<String> STORED = ConcurrentHashMap.newKeySet();

    @TestConfiguration
    static class Fakes {
        @Bean PhotoStorage fakeStorage() {
            return new PhotoStorage() {
                @Override public UploadTarget prepareUpload(String key, String contentType, long sizeBytes) {
                    return new UploadTarget("https://storage.test/" + key, Instant.parse("2030-01-01T00:00:00Z"));
                }
                @Override public UploadTarget viewUrl(String key) {
                    return new UploadTarget("https://storage.test/view/" + key, Instant.parse("2030-01-01T00:00:00Z"));
                }
                @Override public void deleteImage(String key) { STORED.remove(key); }
                @Override public boolean exists(String key, long sizeBytes) { return STORED.contains(key); }
            };
        }

        @Bean @Primary IdentityAdminClient fakeIdentities() {
            return new IdentityAdminClient() {
                @Override public List<Session> sessions(String userId) { return List.of(); }
                @Override public void deleteSession(String userId, String sessionId) {}
                @Override public List<Credential> credentials(String userId) { return List.of(); }
                @Override public void deleteCredential(String userId, String credentialId) {}
                @Override public Optional<String> verifiedPhone(String userId) {
                    if (userId.startsWith("nophone")) throw new ApiException(HttpStatus.BAD_GATEWAY, "identity_admin_unavailable", "x");
                    return Optional.of("+77000000000");
                }
            };
        }
    }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;
    @Autowired ApplicationContext context;

    private static String uid() { return "acc-" + BookingApiTest.uid(); }

    private static org.springframework.test.web.servlet.request.RequestPostProcessor me(String sub) { return BookingApiTest.as(sub, "consumer"); }

    private static JsonNode body(ResultActions r) throws Exception {
        return BookingApiTest.JSON.readTree(r.andReturn().getResponse().getContentAsString());
    }

    private String avatar(String sub) throws Exception {
        return body(mvc.perform(post("/api/v1/me/profile/avatar").with(me(sub)).contentType("application/json")
                .content("{\"contentType\":\"image/png\",\"sizeBytes\":100}")).andExpect(status().isCreated())).get("id").asString();
    }

    @Test void phoneIsReturnedAndItsFailureNeverFailsTheProfile() throws Exception {
        mvc.perform(get("/api/v1/me/profile").with(me(uid()))).andExpect(status().isOk()).andExpect(jsonPath("$.phone").value("+77000000000"));
        mvc.perform(get("/api/v1/me/profile").with(me("nophone-" + uid()))).andExpect(status().isOk())
                .andExpect(jsonPath("$.phone").value((Object) null)).andExpect(jsonPath("$.avatarUrl").value((Object) null));
    }

    @Test void avatarUploadReplaceDeleteAndIsolation() throws Exception {
        String a = uid(), b = uid();
        String first = avatar(a);
        mvc.perform(post("/api/v1/me/profile/avatar/" + first + "/confirm").with(me(a))).andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("not_uploaded"));
        STORED.add("avatars/" + first);
        mvc.perform(post("/api/v1/me/profile/avatar/" + first + "/confirm").with(me(b))).andExpect(status().isNotFound());
        mvc.perform(post("/api/v1/me/profile/avatar/" + first + "/confirm").with(me(a))).andExpect(status().isOk())
                .andExpect(jsonPath("$.avatarUrl").value("https://storage.test/view/avatars/" + first));
        mvc.perform(post("/api/v1/me/profile/avatar/" + first + "/confirm").with(me(a))).andExpect(status().isOk());

        String second = avatar(a); // the current one stays until the new one is confirmed
        mvc.perform(get("/api/v1/me/profile").with(me(a))).andExpect(jsonPath("$.avatarUrl").value("https://storage.test/view/avatars/" + first));
        STORED.add("avatars/" + second);
        mvc.perform(post("/api/v1/me/profile/avatar/" + second + "/confirm").with(me(a))).andExpect(status().isOk());
        assertThat(STORED).doesNotContain("avatars/" + first);

        mvc.perform(delete("/api/v1/me/profile/avatar").with(me(b))).andExpect(status().isNoContent());
        assertThat(STORED).contains("avatars/" + second);
        mvc.perform(delete("/api/v1/me/profile/avatar").with(me(a))).andExpect(status().isNoContent());
        mvc.perform(delete("/api/v1/me/profile/avatar").with(me(a))).andExpect(status().isNoContent());
        mvc.perform(get("/api/v1/me/profile").with(me(a))).andExpect(jsonPath("$.avatarUrl").value((Object) null));
        assertThat(STORED).doesNotContain("avatars/" + second);

        for (String bad : List.of("{\"contentType\":\"image/gif\",\"sizeBytes\":1}", "{\"contentType\":\"image/png\",\"sizeBytes\":10485761}"))
            mvc.perform(post("/api/v1/me/profile/avatar").with(me(a)).contentType("application/json").content(bad)).andExpect(status().isBadRequest());
        mvc.perform(delete("/api/v1/me/profile/avatar").with(BookingApiTest.as(a, "business"))).andExpect(status().isForbidden());
    }

    @Test void ownReviewsOnlyNewestFirstWithReply() throws Exception {
        JobFlow.Job j = new JobFlow(mvc).jobAtArrived(31);
        String client = jdbc.sql("SELECT consumer_subject FROM booking_request WHERE id = :id").param("id", j.id()).query(String.class).single();
        jdbc.sql("UPDATE booking_request SET status = 'completed' WHERE id = :id").param("id", j.id()).update();
        mvc.perform(post("/api/v1/booking-requests/" + j.id() + "/review").with(me(client)).contentType("application/json")
                .content("{\"rating\":4,\"comment\":\"Хорошо\"}")).andExpect(status().isCreated());
        mvc.perform(get("/api/v1/me/reviews").with(me(client))).andExpect(status().isOk())
                .andExpect(jsonPath("$.items.length()").value(1)).andExpect(jsonPath("$.items[0].orderId").value(j.id().toString()))
                .andExpect(jsonPath("$.items[0].rating").value(4)).andExpect(jsonPath("$.items[0].comment").value("Хорошо"))
                .andExpect(jsonPath("$.items[0].state").value("unpublished")).andExpect(jsonPath("$.items[0].reply").value((Object) null));
        jdbc.sql("INSERT INTO review_reply(id, review_id, author_role, author_subject, body) SELECT :id, id, 'business', 'b', 'Спасибо' FROM review WHERE booking_id = :b")
                .param("id", UUID.randomUUID()).param("b", j.id()).update();
        mvc.perform(get("/api/v1/me/reviews").with(me(client))).andExpect(jsonPath("$.items[0].reply").value("Спасибо"));
        mvc.perform(get("/api/v1/me/reviews").with(me(uid()))).andExpect(jsonPath("$.items.length()").value(0));
        mvc.perform(get("/api/v1/me/reviews").with(BookingApiTest.as(client, "pro"))).andExpect(status().isForbidden());
    }

    @Test void deletionRequestIsIdempotentCancellableAndRefusedWithActiveOrders() throws Exception {
        String a = uid(), b = uid();
        mvc.perform(get("/api/v1/me/account-deletion").with(me(a))).andExpect(jsonPath("$.status").value("none"));
        for (String bad : List.of("{}", "{\"confirm\":false}"))
            mvc.perform(post("/api/v1/me/account-deletion").with(me(a)).contentType("application/json").content(bad)).andExpect(status().isBadRequest());
        JsonNode first = requestDeletion(a);
        assertThat(first.get("status").asString()).isEqualTo("pending");
        assertThat(Instant.parse(first.get("scheduledFor").asString()))
                .isEqualTo(Instant.parse(first.get("requestedAt").asString()).plusSeconds(30L * 24 * 3600));
        assertThat(requestDeletion(a)).isEqualTo(first);
        mvc.perform(get("/api/v1/me/account-deletion").with(me(b))).andExpect(jsonPath("$.status").value("none"));
        mvc.perform(delete("/api/v1/me/account-deletion").with(me(b))).andExpect(status().isOk());
        mvc.perform(get("/api/v1/me/account-deletion").with(me(a))).andExpect(jsonPath("$.status").value("pending"));
        mvc.perform(delete("/api/v1/me/account-deletion").with(me(a))).andExpect(jsonPath("$.status").value("none"));
        mvc.perform(get("/api/v1/me/account-deletion").with(me(a))).andExpect(jsonPath("$.status").value("none"));

        JobFlow.Job j = new JobFlow(mvc).jobAtArrived(32);
        String client = jdbc.sql("SELECT consumer_subject FROM booking_request WHERE id = :id").param("id", j.id()).query(String.class).single();
        mvc.perform(post("/api/v1/me/account-deletion").with(me(client)).contentType("application/json").content("{\"confirm\":true}"))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("active_orders"));
        mvc.perform(post("/api/v1/me/account-deletion").with(BookingApiTest.as(a, "control")).contentType("application/json").content("{\"confirm\":true}"))
                .andExpect(status().isForbidden());
    }

    private JsonNode requestDeletion(String sub) throws Exception {
        return body(mvc.perform(post("/api/v1/me/account-deletion").with(me(sub)).contentType("application/json").content("{\"confirm\":true}"))
                .andExpect(status().isOk()));
    }

    @Test void sweeperIsOffByDefault() {
        assertThat(context.containsBean("accountDeletionSweeper")).isFalse();
    }
}
