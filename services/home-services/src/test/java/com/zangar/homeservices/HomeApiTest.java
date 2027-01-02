package com.zangar.homeservices;

import com.zangar.homeservices.media.domain.PhotoStorage;
import java.time.Instant;
import java.util.Set;
import java.util.UUID;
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
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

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
        // Bookable slots need an available specialist (B10 availability).
        mvc.perform(post("/api/v1/partner/specialists").with(BookingApiTest.as(sub, "business")).contentType("application/json")
                .content("{\"name\":\"Мастер " + sub + "\"}")).andExpect(status().isCreated());
        return sub;
    }

    /** A city that exists only for this test (slugs are letters and dashes), so the ranked popular list holds nothing but this test's own offers. */
    private String isolatedCity() {
        StringBuilder sb = new StringBuilder("t-");
        for (char c : BookingApiTest.uid().replace("-", "").toCharArray()) sb.append((char) ('a' + Character.digit(c, 16)));
        String slug = sb.toString();
        jdbc.sql("INSERT INTO city(slug, name_ru, name_kk, name_en) VALUES (:s, :s, :s, :s)").param("s", slug).update();
        return slug;
    }

    /** A consumer whose selected city is the given one. */
    private String consumerIn(String city) {
        String me = "c-" + BookingApiTest.uid();
        jdbc.sql("INSERT INTO user_profile(subject, city) VALUES (:s, :c)").param("s", me).param("c", city).update();
        return me;
    }

    private JsonNode popular(String me, String id) throws Exception {
        for (JsonNode n : body(mvc.perform(get("/api/v1/me/home").with(BookingApiTest.as(me, "consumer"))).andExpect(status().isOk()).andReturn()).get("recommended")) {
            if (n.get("id").asString().equals(id)) return n;
        }
        throw new AssertionError("service not in recommended: " + id);
    }

    private String offer(String biz, String city, String title, int price) throws Exception {
        return body(mvc.perform(post("/api/v1/partner/services").with(BookingApiTest.as(biz, "business")).contentType("application/json")
                .content("{\"city\":\"" + city + "\",\"title\":\"" + title + "\",\"summary\":\"S\",\"categoryId\":\"3f1c0001-0000-4000-8000-000000000001\",\"priceFrom\":" + price + ",\"masterName\":\"M\"}"))
                .andExpect(status().isCreated()).andReturn()).get("id").asString();
    }

    @Test void aServiceWithoutANamedMasterShowsTheCompanyName() throws Exception {
        String biz = partner();
        JsonNode created = body(mvc.perform(post("/api/v1/partner/services").with(BookingApiTest.as(biz, "business")).contentType("application/json")
                .content("{\"city\":\"almaty\",\"title\":\"No master\",\"summary\":\"S\",\"categoryId\":\"3f1c0001-0000-4000-8000-000000000001\",\"priceFrom\":1000}"))
                .andExpect(status().isCreated()).andReturn());
        org.junit.jupiter.api.Assertions.assertEquals("Home " + biz, created.get("master").get("name").asString());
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

    @Test void homeIsPublicForGuestsAndRoles() throws Exception {
        // Guest Mode: Home is a public read; a consumer token personalizes it (covered elsewhere).
        mvc.perform(get("/api/v1/me/home")).andExpect(status().isOk());
        for (String role : new String[] {"business", "pro"}) mvc.perform(get("/api/v1/me/home").with(BookingApiTest.as("x-" + role, role))).andExpect(status().isOk());
    }

    @Test void popularServicesAreRankedAndFilteredByCityWithRealPriceAndPersistentFavourites() throws Exception {
        String biz = partner();
        String city = isolatedCity();
        String me = consumerIn(city);
        String older = offer(biz, city, "Старая услуга " + BookingApiTest.uid(), 3000);
        String newer = offer(biz, city, "Новая услуга " + BookingApiTest.uid(), 4000);
        String demanded = offer(biz, city, "Востребованная " + BookingApiTest.uid(), 5000);
        String featured = offer(biz, city, "Установка смесителя " + BookingApiTest.uid(), 6000);
        String hidden = offer(biz, city, "Скрытая " + BookingApiTest.uid(), 1000);
        ensureCity(city + "-x");
        String elsewhere = offer(biz, city + "-x", "Другой город " + BookingApiTest.uid(), 1000);
        mvc.perform(put("/api/v1/control/services/" + featured + "/featured").with(BookingApiTest.control()).contentType("application/json").content("{\"featured\":true}"))
                .andExpect(status().isNoContent());
        mvc.perform(put("/api/v1/control/services/" + featured + "/featured").with(BookingApiTest.as("c", "consumer")).contentType("application/json").content("{\"featured\":true}"))
                .andExpect(status().isForbidden());
        mvc.perform(put("/api/v1/control/services/00000000-0000-4000-8000-000000000999/featured").with(BookingApiTest.control()).contentType("application/json").content("{\"featured\":true}"))
                .andExpect(status().isNotFound());
        jdbc.sql("UPDATE service_offer SET active = false WHERE id = CAST(:id AS uuid)").param("id", hidden).update();
        // live demand: one pending request on `demanded`
        String slot = BookingApiTest.slot(9, 10);
        mvc.perform(post("/api/v1/booking-requests").with(BookingApiTest.as("d-" + BookingApiTest.uid(), "consumer")).header("Idempotency-Key", "k-" + BookingApiTest.uid())
                .contentType("application/json").content("{\"serviceId\":\"" + demanded + "\",\"slot\":\"" + slot + "\",\"street\":\"ул. Абая 10\",\"apartment\":\"1\"}"))
                .andExpect(status().isCreated());

        // popular is what customers order: only the ordered service; the rest, featured or not, is not popular
        mvc.perform(get("/api/v1/me/home").with(BookingApiTest.as(me, "consumer"))).andExpect(status().isOk())
                .andExpect(jsonPath("$.popular.length()").value(1))
                .andExpect(jsonPath("$.popular[0].id").value(demanded)).andExpect(jsonPath("$.popular[0].priceFrom").value(5000))
                .andExpect(jsonPath("$.recommended[0].id").value(featured))
                .andExpect(jsonPath("$.newServices.length()").value(2))
                .andExpect(jsonPath("$.newServices[?(@.id=='" + hidden + "')]").isEmpty())
                .andExpect(jsonPath("$.newServices[?(@.id=='" + elsewhere + "')]").isEmpty())
                .andExpect(jsonPath("$.popular[0].favorite").value(false));

        mvc.perform(put("/api/v1/me/favorites/" + featured).with(BookingApiTest.as(me, "consumer"))).andExpect(status().isNoContent());
        mvc.perform(put("/api/v1/me/favorites/" + featured).with(BookingApiTest.as(me, "consumer"))).andExpect(status().isNoContent()); // idempotent
        assertThat(popular(me, featured).get("favorite").asBoolean()).isTrue();
        // another user (same city) does not see my favourite
        assertThat(popular(consumerIn(city), featured).get("favorite").asBoolean()).isFalse();
        mvc.perform(delete("/api/v1/me/favorites/" + featured).with(BookingApiTest.as(me, "consumer"))).andExpect(status().isNoContent());
        mvc.perform(delete("/api/v1/me/favorites/" + featured).with(BookingApiTest.as(me, "consumer"))).andExpect(status().isNoContent());
        assertThat(popular(me, featured).get("favorite").asBoolean()).isFalse();
        mvc.perform(put("/api/v1/me/favorites/" + hidden).with(BookingApiTest.as(me, "consumer"))).andExpect(status().isNotFound());
        mvc.perform(put("/api/v1/me/favorites/00000000-0000-4000-8000-000000000999").with(BookingApiTest.as(me, "consumer"))).andExpect(status().isNotFound());

        // the favourites list: newest favourite first, only the caller's own, only active services
        mvc.perform(put("/api/v1/me/favorites/" + older).with(BookingApiTest.as(me, "consumer"))).andExpect(status().isNoContent());
        mvc.perform(put("/api/v1/me/favorites/" + newer).with(BookingApiTest.as(me, "consumer"))).andExpect(status().isNoContent());
        mvc.perform(get("/api/v1/me/favorites").with(BookingApiTest.as(me, "consumer"))).andExpect(status().isOk())
                .andExpect(jsonPath("$.length()").value(2))
                .andExpect(jsonPath("$[0].id").value(newer)).andExpect(jsonPath("$[0].favorite").value(true))
                .andExpect(jsonPath("$[1].id").value(older));
        // one under moderation again stays saved, is left out, and comes back when approved
        jdbc.sql("UPDATE service_offer SET moderation_state = 'pending' WHERE id = CAST(:id AS uuid)").param("id", older).update();
        mvc.perform(get("/api/v1/me/favorites").with(BookingApiTest.as(me, "consumer"))).andExpect(jsonPath("$.length()").value(1));
        jdbc.sql("UPDATE service_offer SET moderation_state = 'approved' WHERE id = CAST(:id AS uuid)").param("id", older).update();
        mvc.perform(get("/api/v1/me/favorites").with(BookingApiTest.as(me, "consumer"))).andExpect(jsonPath("$.length()").value(2));
        mvc.perform(get("/api/v1/me/favorites").with(BookingApiTest.as(consumerIn(city), "consumer"))).andExpect(status().isOk())
                .andExpect(jsonPath("$.length()").value(0));
        mvc.perform(get("/api/v1/me/favorites").with(BookingApiTest.as("biz-" + BookingApiTest.uid(), "business"))).andExpect(status().isForbidden());
        // the documented lang query parameter localizes the list
        jdbc.sql("UPDATE service_offer SET title_kk = 'Қазақша атау' WHERE id = CAST(:id AS uuid)").param("id", newer).update();
        var kk = mvc.perform(get("/api/v1/me/favorites").param("lang", "kk").with(BookingApiTest.as(me, "consumer"))).andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString(java.nio.charset.StandardCharsets.UTF_8);
        assertThat(kk).contains("Қазақша атау");
        // a deactivated favourite drops out of the list instead of opening a 404 details screen
        jdbc.sql("UPDATE service_offer SET active = false WHERE id = CAST(:id AS uuid)").param("id", older).update();
        mvc.perform(get("/api/v1/me/favorites").with(BookingApiTest.as(me, "consumer"))).andExpect(status().isOk())
                .andExpect(jsonPath("$.length()").value(1))
                .andExpect(jsonPath("$[0].id").value(newer));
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

    private String withRevision(String spec, String revision) { return spec.substring(0, spec.length() - 1) + ",\"revision\":\"" + revision + "\"}"; }

    @Test void coverImagesNeedConfirmedUploadsAndAreServedAsViewUrls() throws Exception {
        String biz = partner();
        String city = isolatedCity();
        String offer = offer(biz, city, "Фото " + BookingApiTest.uid(), 7000);
        String spec = "{\"contentType\":\"image/jpeg\",\"sizeBytes\":1234}";
        String me = consumerIn(city);
        String base = "catalog/services/" + offer + "/";
        JsonNode up = body(mvc.perform(post("/api/v1/partner/services/" + offer + "/image").with(BookingApiTest.as(biz, "business")).contentType("application/json").content(spec))
                .andExpect(status().isOk()).andReturn());
        String rev = up.get("revision").asString();
        assertThat(up.get("uploadUrl").asString()).isEqualTo("https://storage.test/put/" + base + rev);
        mvc.perform(post("/api/v1/partner/services/" + offer + "/image/confirm").with(BookingApiTest.as(biz, "business")).contentType("application/json").content(spec))
                .andExpect(status().isBadRequest()).andExpect(jsonPath("$.code").value("revision_required"));
        mvc.perform(post("/api/v1/partner/services/" + offer + "/image/confirm").with(BookingApiTest.as(biz, "business")).contentType("application/json").content(withRevision(spec, rev)))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("not_uploaded"));
        mvc.perform(put("/api/v1/control/services/" + offer + "/featured").with(BookingApiTest.control()).contentType("application/json").content("{\"featured\":true}")).andExpect(status().isNoContent());
        assertThat(popular(me, offer).get("imageUrl").isNull()).as("no image before the upload is confirmed").isTrue();
        STORED.add(base + rev);
        mvc.perform(post("/api/v1/partner/services/" + offer + "/image/confirm").with(BookingApiTest.as(biz, "business")).contentType("application/json").content(withRevision(spec, rev)))
                .andExpect(status().isNoContent());
        assertThat(popular(me, offer).get("imageUrl").asString()).isEqualTo("https://storage.test/view/" + base + rev);
        // a replacement is uploaded to its own object and does not change the published cover until it is confirmed
        String rev2 = body(mvc.perform(post("/api/v1/partner/services/" + offer + "/image").with(BookingApiTest.as(biz, "business")).contentType("application/json").content(spec))
                .andExpect(status().isOk()).andReturn()).get("revision").asString();
        assertThat(rev2).isNotEqualTo(rev);
        assertThat(popular(me, offer).get("imageUrl").asString()).endsWith(base + rev);
        mvc.perform(post("/api/v1/partner/services/" + offer + "/image/confirm").with(BookingApiTest.as(biz, "business")).contentType("application/json").content(withRevision(spec, rev2)))
                .andExpect(status().isConflict());
        assertThat(popular(me, offer).get("imageUrl").asString()).endsWith(base + rev);
        // another partner cannot touch it; unsupported types are refused
        String intruder = partner();
        mvc.perform(post("/api/v1/partner/services/" + offer + "/image").with(BookingApiTest.as(intruder, "business")).contentType("application/json").content(spec))
                .andExpect(status().isNotFound());
        mvc.perform(post("/api/v1/partner/services/" + offer + "/image").with(BookingApiTest.as(biz, "business")).contentType("application/json")
                .content("{\"contentType\":\"image/gif\",\"sizeBytes\":10}")).andExpect(status().isBadRequest());

        // banner images are Control-only
        String banner = "3f1c0002-0000-4000-8000-000000000001";
        try {
            bannerImage(banner, spec, me);
        } finally {
            jdbc.sql("UPDATE home_banner SET image_key = NULL WHERE id = CAST(:id AS uuid)").param("id", banner).update(); // leave the seeded banner as found
            STORED.removeIf(k -> k.startsWith("catalog/banners/" + banner + "/"));
        }
    }

    private void bannerImage(String banner, String spec, String me) throws Exception {
        String brev = body(mvc.perform(post("/api/v1/control/banners/" + banner + "/image").with(BookingApiTest.control()).contentType("application/json").content(spec)).andExpect(status().isOk()).andReturn())
                .get("revision").asString();
        STORED.add("catalog/banners/" + banner + "/" + brev);
        mvc.perform(post("/api/v1/control/banners/" + banner + "/image/confirm").with(BookingApiTest.control()).contentType("application/json").content(withRevision(spec, brev))).andExpect(status().isNoContent());
        MvcResult home = mvc.perform(get("/api/v1/me/home").with(BookingApiTest.as(me, "consumer"))).andExpect(status().isOk()).andReturn();
        assertThat(body(home).get("banners").get(0).get("imageUrl").asString()).isEqualTo("https://storage.test/view/catalog/banners/" + banner + "/" + brev);
        mvc.perform(post("/api/v1/control/banners/00000000-0000-4000-8000-000000000999/image").with(BookingApiTest.control()).contentType("application/json").content(spec))
                .andExpect(status().isNotFound());
        mvc.perform(post("/api/v1/control/banners/" + banner + "/image").with(BookingApiTest.as("b", "business")).contentType("application/json").content(spec))
                .andExpect(status().isForbidden());
    }

    private static final String CATALOG = "/api/v1/me/catalog/categories";
    private static final String PLUMBING = "3f1c0001-0000-4000-8000-000000000002";

    @Test
    @org.springframework.transaction.annotation.Transactional
    void catalogSearchUsesCityLocaleAndCategoryWithoutChangingHome() throws Exception {
        String city = isolatedCity();
        String me = consumerIn(city);
        String otherCity = isolatedCity();
        String biz = partner();
        String local = offer(biz, city, "Замена сифона", 3000);
        String remote = offer(biz, otherCity, "Монтаж сифончика", 3000);
        jdbc.sql("UPDATE service_offer SET category_id = CAST(:category AS uuid) WHERE id IN (CAST(:local AS uuid), CAST(:remote AS uuid))")
                .param("category", PLUMBING).param("local", local).param("remote", remote).update();
        jdbc.sql("INSERT INTO service_category(id, title_ru, title_kk, title_en, cities, active) VALUES "
                + "(gen_random_uuid(), 'СИФОН', 'СИФОН', 'Private', ARRAY[:city], false),"
                + "(gen_random_uuid(), 'СИФОН', 'СИФОН', 'Remote', ARRAY[:other], true)")
                .param("city", city).param("other", otherCity).update();

        mvc.perform(get(CATALOG).param("query", "СиФоН").param("lang", "en")
                        .with(BookingApiTest.as(me, "consumer")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.city").value(city))
                .andExpect(jsonPath("$.items.length()").value(1))
                .andExpect(jsonPath("$.items[0].slug").value("plumbing"))
                .andExpect(jsonPath("$.items[0].title").value("Plumbing"))
                .andExpect(jsonPath("$.items[0].rating").doesNotExist())
                .andExpect(jsonPath("$.items[0].reviewCount").value(0))
                .andExpect(jsonPath("$.filters[?(@.title==\"Private\" || @.title==\"Remote\")]").isEmpty());
        mvc.perform(get(CATALOG).param("query", "ТАЗАЛАУ").param("lang", "kk")
                        .with(BookingApiTest.as(me, "consumer")))
                .andExpect(jsonPath("$.items[0].title").value("Тазалау"));
        mvc.perform(get(CATALOG).param("query", "сифон").param("categoryId", "3f1c0001-0000-4000-8000-000000000001")
                        .with(BookingApiTest.as(me, "consumer")))
                .andExpect(jsonPath("$.items.length()").value(0));
        mvc.perform(get(CATALOG).param("query", "сифончик").with(BookingApiTest.as(me, "consumer")))
                .andExpect(jsonPath("$.items.length()").value(0));
        mvc.perform(get(CATALOG).param("query", "%").with(BookingApiTest.as(me, "consumer")))
                .andExpect(jsonPath("$.items.length()").value(0));
        mvc.perform(get(CATALOG).param("page", "1").param("size", "1").with(BookingApiTest.as(me, "consumer")))
                .andExpect(jsonPath("$.items.length()").value(1))
                .andExpect(jsonPath("$.items[0].slug").value("electrical"))
                .andExpect(jsonPath("$.hasMore").value(true));
        mvc.perform(get(CATALOG).param("page", "10000").param("size", "1").with(BookingApiTest.as(me, "consumer")))
                .andExpect(jsonPath("$.hasMore").value(false));
    }

    @Test
    void catalogEnforcesRolesAndValidatedParameters() throws Exception {
        // Guest Mode: the catalog list is a public read for anonymous and any signed-in role.
        mvc.perform(get(CATALOG)).andExpect(status().isOk());
        mvc.perform(get(CATALOG).with(BookingApiTest.as("catalog-business", "business"))).andExpect(status().isOk());
        var consumer = BookingApiTest.as("catalog-consumer", "consumer");
        mvc.perform(get(CATALOG).param("size", "0").with(consumer)).andExpect(status().isBadRequest());
        mvc.perform(get(CATALOG).param("categoryId", "bad").with(consumer)).andExpect(status().isBadRequest());
        mvc.perform(get(CATALOG).param("lang", "bad").with(consumer)).andExpect(status().isBadRequest());
        mvc.perform(get(CATALOG).param("query", "a".repeat(121)).with(consumer)).andExpect(status().isBadRequest());
        mvc.perform(get(CATALOG).param("city", "catalog-missing-city").with(consumer)).andExpect(status().isNotFound());
    }

    private String reviewFixture(String offerId, int rating, boolean published) {
        String reviewId = UUID.randomUUID().toString();
        String bookingId = UUID.randomUUID().toString();
        jdbc.sql("""
                INSERT INTO booking_request(id, offer_id, partner_id, consumer_subject, slot_start, street,
                                            apartment, status, idempotency_key)
                SELECT CAST(:booking AS uuid), id, partner_id, :booking, current_timestamp, 'Test street',
                       '1', 'completed', :booking
                FROM service_offer WHERE id = CAST(:offer AS uuid)
                """).param("booking", bookingId).param("offer", offerId).update();
        jdbc.sql("""
                INSERT INTO review(id, booking_id, consumer_subject, rating, published)
                VALUES (CAST(:review AS uuid), CAST(:booking AS uuid), :booking, :rating, :published)
                """).param("review", reviewId).param("booking", bookingId)
                .param("rating", rating).param("published", published).update();
        return reviewId;
    }

    @Test
    @org.springframework.transaction.annotation.Transactional
    void catalogCountsOnlyPublishedReviewsInTheSelectedCity() throws Exception {
        String biz = partner();
        String localCity = isolatedCity();
        String me = consumerIn(localCity);
        String local = offer(biz, localCity, "Fixture A", 3000);
        String remote = offer(biz, isolatedCity(), "Fixture B", 3000);
        jdbc.sql("UPDATE service_offer SET category_id = CAST(:category AS uuid) WHERE id IN (CAST(:local AS uuid), CAST(:remote AS uuid))")
                .param("category", PLUMBING).param("local", local).param("remote", remote).update();
        reviewFixture(remote, 1, true);
        reviewFixture(local, 5, true);
        String second = reviewFixture(local, 2, false);
        var request = get(CATALOG).param("categoryId", PLUMBING).with(BookingApiTest.as(me, "consumer"));
        mvc.perform(request).andExpect(jsonPath("$.items[0].rating").value(5.0))
                .andExpect(jsonPath("$.items[0].reviewCount").value(1));
        String path = "/api/v1/control/reviews/" + second + "/publication";
        String publication = "{\"published\":true}";
        mvc.perform(put(path).with(BookingApiTest.as(me, "consumer")).contentType("application/json").content(publication))
                .andExpect(status().isForbidden());
        mvc.perform(put(path).with(BookingApiTest.control()).contentType("application/json").content(publication))
                .andExpect(status().isNoContent());
        mvc.perform(request).andExpect(jsonPath("$.items[0].rating").value(3.5))
                .andExpect(jsonPath("$.items[0].reviewCount").value(2));
        // Retries must not duplicate the event and the actor must come from the verified principal.
        mvc.perform(put(path).with(BookingApiTest.control()).contentType("application/json").content(publication))
                .andExpect(status().isNoContent());
        assertThat(jdbc.sql("SELECT actor_subject FROM review_moderation_event WHERE review_id = CAST(:id AS uuid)")
                .param("id", second).query(String.class).list()).containsExactly("ctl");
        mvc.perform(put(path).with(BookingApiTest.control()).contentType("application/json").content("{\"published\":false}"))
                .andExpect(status().isNoContent());
        mvc.perform(get("/api/v1/control/reviews/" + second).with(BookingApiTest.control()))
                .andExpect(status().isOk()).andExpect(jsonPath("$.moderationHistory.length()").value(2))
                .andExpect(jsonPath("$.moderationHistory[0].published").value(false))
                .andExpect(jsonPath("$.moderationHistory[1].published").value(true))
                .andExpect(jsonPath("$.moderationHistory[0].createdAt").isNotEmpty())
                .andExpect(jsonPath("$.moderationHistory[0].actorSubject").doesNotExist());
    }

    @Test
    @org.springframework.transaction.annotation.Transactional
    void categoryCoverPublishesOnlyAfterConfirmedUpload() throws Exception {
        String path = "/api/v1/control/categories/" + PLUMBING + "/image";
        String spec = "{\"contentType\":\"image/jpeg\",\"sizeBytes\":1234}";
        JsonNode response = body(mvc.perform(post(path).with(BookingApiTest.control())
                        .contentType("application/json").content(spec))
                .andExpect(status().isOk()).andReturn());
        String revision = response.get("revision").asString();
        String object = "catalog/categories/" + PLUMBING + "/" + revision;
        assertThat(response.get("uploadUrl").asString()).isEqualTo("https://storage.test/put/" + object);
        mvc.perform(post(path + "/confirm").with(BookingApiTest.control()).contentType("application/json")
                .content(withRevision(spec, revision))).andExpect(status().isConflict());
        STORED.add(object);
        try {
            mvc.perform(post(path + "/confirm").with(BookingApiTest.control()).contentType("application/json")
                    .content(withRevision(spec, revision))).andExpect(status().isNoContent());
            mvc.perform(get(CATALOG).param("categoryId", PLUMBING).with(BookingApiTest.as("img-catalog", "consumer")))
                    .andExpect(jsonPath("$.items[0].imageUrl").value("https://storage.test/view/" + object));
        } finally {
            STORED.remove(object);
        }
    }
}
