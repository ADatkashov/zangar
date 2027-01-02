package com.zangar.beauty;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.zangar.beauty.media.InMemoryPhotoStorage;
import com.zangar.beauty.media.SyntheticImages;
import org.junit.jupiter.api.Test;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Bean;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;

/** Confirming an upload records the cleaned copy, not the object the client could write to. */
@SpringBootTest
@AutoConfigureMockMvc
class SealedUploadApiTest extends BookingTestBase {
    @DynamicPropertySource
    static void photos(DynamicPropertyRegistry r) { r.add("zangar.photos.provider", () -> "fake"); }

    static final InMemoryPhotoStorage STORAGE = new InMemoryPhotoStorage();

    @TestConfiguration
    static class Fakes {
        @Bean InMemoryPhotoStorage fakeStorage() { return STORAGE; }
    }

    @Test
    void confirmedGalleryImagePointsAtTheCleanedCopy() throws Exception {
        Salon salon = salon("Seal");
        String serviceId = service(salon, "Cut", 5000, 60, 0);
        String url = "/api/v1/partner/services/" + serviceId + "/gallery";
        byte[] photo = SyntheticImages.jpeg(6);
        String spec = "\"contentType\":\"image/jpeg\",\"sizeBytes\":" + photo.length;
        String revision = ok(post(url).with(as(salon.biz(), "business")).contentType("application/json")
                .content("{" + spec + "}")).get("revision").asString();
        String key = "catalog/services/" + serviceId + "/" + revision;
        STORAGE.objects.put(key, photo);
        STORAGE.wroteInTransaction = true;
        for (int i = 0; i < 2; i++) {
            mvc.perform(post(url + "/confirm").with(as(salon.biz(), "business")).contentType("application/json")
                    .content("{" + spec + ",\"revision\":\"" + revision + "\"}")).andExpect(status().isNoContent());
        }
        assertThat(STORAGE.wroteInTransaction).isFalse();
        assertThat(jdbc.sql("SELECT image_key FROM service_offer_image").query(String.class).list())
                .containsExactly(key + ".clean");
        assertThat(STORAGE.objects).containsKey(key + ".clean").doesNotContainKey(key);
    }
}
