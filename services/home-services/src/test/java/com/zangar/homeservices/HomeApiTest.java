package com.zangar.homeservices;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.zangar.homeservices.booking.PhotoStorage;
import java.time.Instant;
import java.util.Set;
import java.util.concurrent.ConcurrentHashMap;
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
import org.springframework.test.web.servlet.MvcResult;
import tools.jackson.databind.JsonNode;

/** Client Home: aggregated read (city, banners, categories, popular services, unread), favourites and cover images. */
@SpringBootTest
@AutoConfigureMockMvc
class HomeApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); r.add("zangar.photos.provider", () -> "fake"); }

    static final Set<String> STORED = ConcurrentHashMap.newKeySet();

    @TestConfiguration
    static class Fake {
        @Bean PhotoStorage fakeStorage() {
            return new PhotoStorage() {
                @Override public UploadTarget prepareUpload(String key, String contentType, long sizeBytes) {
                    return new UploadTarget("https://storage.test/put/" + key, Instant.parse("2030-01-01T00:00:00Z"));
                }
                @Override public UploadTarget viewUrl(String key) { return new UploadTarget("https://storage.test/view/" + key, Instant.parse("2030-01-01T00:00:00Z")); }
                @Override public boolean exists(String key, long sizeBytes) { return STORED.contains(key); }
            };
        }
    }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    private JsonNode body(MvcResult r) throws Exception { return BookingApiTest.JSON.readTree(r.getResponse().getContentAsString()); }

    private String partner() throws Exception {
        String sub = "biz-" + BookingApiTest.uid();
        mvc.perform(post("/api/v1/control/partners").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"name\":\"Home " + sub + "\",\"memberSubject\":\"" + sub + "\"}")).andExpect(status().isCreated());
        return sub;
    }

    private JsonNode popular(String me, String id) throws Exception {
        for (JsonNode n : body(mvc.perform(get("/api/v1/me/home").with(BookingApiTest.as(me, "consumer"))).andExpect(status().isOk()).andReturn()).get("popular")) {
            if (n.get("id").asString().equals(id)) return n;
        }
        throw new AssertionError("service not in popular: " + id);
    }

    private String offer(String biz, String city, String title, int price) throws Exception {
        return body(mvc.perform(post("/api/v1/partner/services").with(BookingApiTest.as(biz, "business")).contentType("application/json")
                .content("{\"city\":\"" + city + "\",\"title\":\"" + title + "\",\"summary\":\"S\",\"priceFrom\":" + price + ",\"masterName\":\"M\"}"))
                .andExpect(status().isCreated()).andReturn()).get("id").asString();
    }

    @Test void homeReturnsSeededCategoriesBannerAndDefaultCity() throws Exception {
        mvc.perform(get("/api/v1/me/home").with(BookingApiTest.as("h-" + BookingApiTest.uid(), "consumer")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.city.slug").value("almaty")).andExpect(jsonPath("$.city.name").value("Алматы"))
                .andExpect(jsonPath("$.unreadNotifications").value(0))
                .andExpect(jsonPath("$.categories.length()").value(8))
                .andExpect(jsonPath("$.categories[0].title").value("Сантехника")).andExpect(jsonPath("$.categories[0].icon").value("plumbing"))
                .andExpect(jsonPath("$.categories[7].title").value("Другие услуги"))
                .andExpect(jsonPath("$.banners[0].title").value("Домашние услуги для вашего дома"))
                .andExpect(jsonPath("$.banners[0].action.type").value("catalog"));
        mvc.perform(get("/api/v1/me/home?lang=en").with(BookingApiTest.as("h-" + BookingApiTest.uid(), "consumer")))
                .andExpect(jsonPath("$.categories[0].title").value("Plumbing")).andExpect(jsonPath("$.banners[0].cta").value("Order a service"));
        mvc.perform(get("/api/v1/me/home?lang=xx").with(BookingApiTest.as("h-1", "consumer"))).andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("invalid_language"));
    }

    @Test void homeOnlyForConsumers() throws Exception {
        mvc.perform(get("/api/v1/me/home")).andExpect(status().isUnauthorized());
        for (String role : new String[] {"business", "pro"}) mvc.perform(get("/api/v1/me/home").with(BookingApiTest.as("x-" + role, role))).andExpect(status().isForbidden());
    }

    @Test void popularServicesAreTheUsersCityWithRealPriceAndPersistentFavourites() throws Exception {
        String biz = partner();
        String city = "almaty";
        String cheap = offer(biz, city, "Установка смесителя " + BookingApiTest.uid(), 6000);
        String other = offer(biz, "karaganda", "Другой город " + BookingApiTest.uid(), 1000);
        jdbc.sql("UPDATE service_offer SET featured = true WHERE id = CAST(:id AS uuid)").param("id", cheap).update();
        String me = "fav-" + BookingApiTest.uid();

        mvc.perform(get("/api/v1/me/home").with(BookingApiTest.as(me, "consumer")))
                .andExpect(jsonPath("$.popular[?(@.id=='" + cheap + "')].priceFrom").value(6000))
                .andExpect(jsonPath("$.popular[?(@.id=='" + cheap + "')].favorite").value(false))
                .andExpect(jsonPath("$.popular[?(@.id=='" + other + "')]").isEmpty())
                .andExpect(jsonPath("$.popular[0].id").value(cheap));

        mvc.perform(put("/api/v1/me/favorites/" + cheap).with(BookingApiTest.as(me, "consumer"))).andExpect(status().isNoContent());
        mvc.perform(put("/api/v1/me/favorites/" + cheap).with(BookingApiTest.as(me, "consumer"))).andExpect(status().isNoContent()); // idempotent
        mvc.perform(get("/api/v1/me/home").with(BookingApiTest.as(me, "consumer"))).andExpect(jsonPath("$.popular[?(@.id=='" + cheap + "')].favorite").value(true));
        // another user does not see my favourite
        mvc.perform(get("/api/v1/me/home").with(BookingApiTest.as("fav-other", "consumer"))).andExpect(jsonPath("$.popular[?(@.id=='" + cheap + "')].favorite").value(false));
        mvc.perform(delete("/api/v1/me/favorites/" + cheap).with(BookingApiTest.as(me, "consumer"))).andExpect(status().isNoContent());
        mvc.perform(delete("/api/v1/me/favorites/" + cheap).with(BookingApiTest.as(me, "consumer"))).andExpect(status().isNoContent());
        mvc.perform(get("/api/v1/me/home").with(BookingApiTest.as(me, "consumer"))).andExpect(jsonPath("$.popular[?(@.id=='" + cheap + "')].favorite").value(false));
        mvc.perform(put("/api/v1/me/favorites/00000000-0000-4000-8000-000000000999").with(BookingApiTest.as(me, "consumer"))).andExpect(status().isNotFound());
    }

    @Test void selectedCityAndUnreadCountComeFromTheUsersOwnData() throws Exception {
        String biz = partner();
        String offer = offer(biz, "almaty", "Монтаж освещения " + BookingApiTest.uid(), 5000);
        jdbc.sql("INSERT INTO city(slug, name_ru, name_kk, name_en) VALUES ('astana', 'Астана', 'Астана', 'Astana') ON CONFLICT DO NOTHING").update();
        String me = "city-" + BookingApiTest.uid();
        jdbc.sql("INSERT INTO user_profile(subject, city) VALUES (:s, 'astana')").param("s", me).update();
        mvc.perform(get("/api/v1/me/home").with(BookingApiTest.as(me, "consumer")))
                .andExpect(jsonPath("$.city.slug").value("astana")).andExpect(jsonPath("$.popular[?(@.id=='" + offer + "')]").isEmpty());
        // a partner confirmation of my request is one unread notification; reading clears it
        String client = "unread-" + BookingApiTest.uid();
        String slot = BookingApiTest.slot(9, 10);
        String id = body(mvc.perform(post("/api/v1/booking-requests").with(BookingApiTest.as(client, "consumer")).header("Idempotency-Key", "k-" + BookingApiTest.uid())
                .contentType("application/json").content("{\"serviceId\":\"" + offer + "\",\"slot\":\"" + slot + "\",\"street\":\"ул. Абая 10\",\"apartment\":\"1\"}"))
                .andExpect(status().isCreated()).andReturn()).get("id").asString();
        mvc.perform(post("/api/v1/partner/booking-requests/" + id + "/confirm").with(BookingApiTest.as(biz, "business"))).andExpect(status().isOk());
        mvc.perform(get("/api/v1/me/home").with(BookingApiTest.as(client, "consumer"))).andExpect(jsonPath("$.unreadNotifications").value(1));
        mvc.perform(post("/api/v1/me/notifications/read").with(BookingApiTest.as(client, "consumer"))).andExpect(status().isNoContent());
        mvc.perform(get("/api/v1/me/home").with(BookingApiTest.as(client, "consumer"))).andExpect(jsonPath("$.unreadNotifications").value(0));
    }

    @Test void coverImagesNeedConfirmedUploadsAndAreServedAsViewUrls() throws Exception {
        String biz = partner();
        String offer = offer(biz, "almaty", "Фото " + BookingApiTest.uid(), 7000);
        String spec = "{\"contentType\":\"image/jpeg\",\"sizeBytes\":1234}";
        String me = "img-" + BookingApiTest.uid();
        mvc.perform(post("/api/v1/partner/services/" + offer + "/image").with(BookingApiTest.as(biz, "business")).contentType("application/json").content(spec))
                .andExpect(status().isOk()).andExpect(jsonPath("$.uploadUrl").value("https://storage.test/put/catalog/services/" + offer + "/cover"));
        mvc.perform(post("/api/v1/partner/services/" + offer + "/image/confirm").with(BookingApiTest.as(biz, "business")).contentType("application/json").content(spec))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("not_uploaded"));
        jdbc.sql("UPDATE service_offer SET featured = true WHERE id = CAST(:id AS uuid)").param("id", offer).update();
        assertThat(popular(me, offer).get("imageUrl").isNull()).as("no image before the upload is confirmed").isTrue();
        STORED.add("catalog/services/" + offer + "/cover");
        mvc.perform(post("/api/v1/partner/services/" + offer + "/image/confirm").with(BookingApiTest.as(biz, "business")).contentType("application/json").content(spec))
                .andExpect(status().isNoContent());
        assertThat(popular(me, offer).get("imageUrl").asString()).isEqualTo("https://storage.test/view/catalog/services/" + offer + "/cover");
        // another partner cannot touch it; unsupported types are refused
        String intruder = partner();
        mvc.perform(post("/api/v1/partner/services/" + offer + "/image").with(BookingApiTest.as(intruder, "business")).contentType("application/json").content(spec))
                .andExpect(status().isNotFound());
        mvc.perform(post("/api/v1/partner/services/" + offer + "/image").with(BookingApiTest.as(biz, "business")).contentType("application/json")
                .content("{\"contentType\":\"image/gif\",\"sizeBytes\":10}")).andExpect(status().isBadRequest());

        // banner images are Control-only
        String banner = "3f1c0002-0000-4000-8000-000000000001";
        mvc.perform(post("/api/v1/control/banners/" + banner + "/image").with(BookingApiTest.control()).contentType("application/json").content(spec)).andExpect(status().isOk());
        STORED.add("catalog/banners/" + banner + "/cover");
        mvc.perform(post("/api/v1/control/banners/" + banner + "/image/confirm").with(BookingApiTest.control()).contentType("application/json").content(spec)).andExpect(status().isNoContent());
        MvcResult home = mvc.perform(get("/api/v1/me/home").with(BookingApiTest.as(me, "consumer"))).andExpect(status().isOk()).andReturn();
        assertThat(body(home).get("banners").get(0).get("imageUrl").asString()).isEqualTo("https://storage.test/view/catalog/banners/" + banner + "/cover");
        mvc.perform(post("/api/v1/control/banners/00000000-0000-4000-8000-000000000999/image").with(BookingApiTest.control()).contentType("application/json").content(spec))
                .andExpect(status().isNotFound());
        mvc.perform(post("/api/v1/control/banners/" + banner + "/image").with(BookingApiTest.as("b", "business")).contentType("application/json").content(spec))
                .andExpect(status().isForbidden());
    }
}
