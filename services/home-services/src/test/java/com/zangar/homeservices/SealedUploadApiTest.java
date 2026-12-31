package com.zangar.homeservices;

import com.zangar.homeservices.media.InMemoryPhotoStorage;
import com.zangar.homeservices.media.SyntheticImages;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Bean;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** Confirming an upload records the cleaned copy, not the object the client could write to. */
@SpringBootTest
@AutoConfigureMockMvc
class SealedUploadApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); r.add("zangar.photos.provider", () -> "fake"); }

    static final InMemoryPhotoStorage STORAGE = new InMemoryPhotoStorage();

    @TestConfiguration
    static class Fakes {
        @Bean InMemoryPhotoStorage fakeStorage() { return STORAGE; }
    }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    @Test void confirmedAvatarPointsAtTheCleanedCopy() throws Exception {
        String sub = "seal-" + BookingApiTest.uid();
        var me = BookingApiTest.as(sub, "consumer");
        byte[] photo = SyntheticImages.jpeg(6);
        String id = BookingApiTest.JSON.readTree(mvc.perform(post("/api/v1/me/profile/avatar").with(me).contentType("application/json")
                        .content("{\"contentType\":\"image/jpeg\",\"sizeBytes\":" + photo.length + "}"))
                .andExpect(status().isCreated()).andReturn().getResponse().getContentAsString()).get("id").asString();
        STORAGE.objects.put("avatars/" + id, photo);
        for (int i = 0; i < 2; i++) {
            mvc.perform(post("/api/v1/me/profile/avatar/" + id + "/confirm").with(me)).andExpect(status().isOk())
                    .andExpect(jsonPath("$.avatarUrl").value("https://storage.test/view/avatars/" + id + ".clean"));
        }
        assertThat(jdbc.sql("SELECT storage_key FROM user_avatar WHERE subject = :s").param("s", sub).query(String.class).single())
                .isEqualTo("avatars/" + id + ".clean");
        assertThat(STORAGE.objects).containsKey("avatars/" + id + ".clean").doesNotContainKey("avatars/" + id);
    }

    @Test void orderReviewAndSupportPhotosAreCopiedOutsideATransaction() throws Exception {
        String support = "/api/v1/me/support-requests/" + java.util.UUID.randomUUID() + "/photos";
        for (String[] flow : new String[][] {
                {"/api/v1/me/order-photos", "order-photos/", "order_photo"},
                {"/api/v1/me/review-photos", "review-photos/", "review_photo"},
                {support, null, "thread_photo"}}) {
            var me = BookingApiTest.as("seal-" + BookingApiTest.uid(), "consumer");
            byte[] photo = SyntheticImages.jpeg(6);
            var created = BookingApiTest.JSON.readTree(mvc.perform(post(flow[0]).with(me).contentType("application/json")
                            .content("{\"contentType\":\"image/jpeg\",\"sizeBytes\":" + photo.length + "}"))
                    .andExpect(status().isCreated()).andReturn().getResponse().getContentAsString());
            String url = created.get("uploadUrl").asString();
            String key = url.substring("https://storage.test/".length());
            String id = key.substring(key.lastIndexOf('/') + 1);
            STORAGE.objects.put(key, photo);
            STORAGE.wroteInTransaction = true;
            mvc.perform(post(flow[0] + "/" + id + "/confirm").with(me)).andExpect(status().isOk())
                    .andExpect(jsonPath("$.status").value("uploaded"));
            assertThat(STORAGE.wroteInTransaction).as(flow[2]).isFalse();
            assertThat(jdbc.sql("SELECT storage_key FROM " + flow[2] + " WHERE id = :id").param("id", java.util.UUID.fromString(id))
                    .query(String.class).single()).isEqualTo(key + ".clean");
        }
    }
}
