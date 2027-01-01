package com.zangar.homeservices;

import com.zangar.homeservices.media.domain.PhotoStorage;
import java.time.Instant;
import java.util.List;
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

/** Client service details: localisation, price rules, rating, gallery, included works, recommended master, favourites and access control. */
@SpringBootTest
@AutoConfigureMockMvc
class ServiceDetailsApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); r.add("zangar.photos.provider", () -> "fake"); }

    static final Set<String> STORED = ConcurrentHashMap.newKeySet();

    @TestConfiguration
    static class Fake {
        @Bean PhotoStorage fakeDetailsStorage() {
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

    private static final String JSON = "application/json";
    private static final String IMAGE = "{\"contentType\":\"image/jpeg\",\"sizeBytes\":1000}";

    private JsonNode body(MvcResult r) throws Exception { return BookingApiTest.JSON.readTree(r.getResponse().getContentAsString()); }

    private String partner() throws Exception {
        String sub = "biz-" + BookingApiTest.uid();
        mvc.perform(post("/api/v1/control/partners").with(BookingApiTest.control()).contentType(JSON)
                .content("{\"name\":\"Details " + sub + "\",\"memberSubject\":\"" + sub + "\"}")).andExpect(status().isCreated());
        return sub;
    }

    private String isolatedCity() {
        StringBuilder sb = new StringBuilder("t-");
        for (char c : BookingApiTest.uid().replace("-", "").toCharArray()) sb.append((char) ('a' + Character.digit(c, 16)));
        String slug = sb.toString();
        jdbc.sql("INSERT INTO city(slug, name_ru, name_kk, name_en) VALUES (:s, :s, :s, :s)").param("s", slug).update();
        return slug;
    }

    private String consumerIn(String city) {
        String me = "c-" + BookingApiTest.uid();
        jdbc.sql("INSERT INTO user_profile(subject, city) VALUES (:s, :c)").param("s", me).param("c", city).update();
        return me;
    }

    private String offer(String biz, String city, String title, int price) throws Exception {
        return body(mvc.perform(post("/api/v1/partner/services").with(BookingApiTest.as(biz, "business")).contentType(JSON)
                .content("{\"city\":\"" + city + "\",\"title\":\"" + title + "\",\"summary\":\"Описание\",\"categoryId\":\"3f1c0001-0000-4000-8000-000000000001\",\"priceFrom\":" + price + ",\"masterName\":\"M\"}"))
                .andExpect(status().isCreated()).andReturn()).get("id").asString();
    }

    private String specialist(String biz, String name) throws Exception {
        return body(mvc.perform(post("/api/v1/partner/specialists").with(BookingApiTest.as(biz, "business")).contentType(JSON).content("{\"name\":\"" + name + "\"}"))
                .andExpect(status().isCreated()).andReturn()).get("id").asString();
    }

    private void content(String biz, String offer, String json) throws Exception {
        mvc.perform(put("/api/v1/partner/services/" + offer + "/content").with(BookingApiTest.as(biz, "business")).contentType(JSON).content(json)).andExpect(status().isNoContent());
    }

    private void link(String biz, String offer, String specialist) throws Exception {
        mvc.perform(put("/api/v1/partner/services/" + offer + "/specialists/" + specialist).with(BookingApiTest.as(biz, "business"))).andExpect(status().isNoContent());
    }

    private JsonNode details(String me, String offer, String query) throws Exception {
        return body(mvc.perform(get("/api/v1/me/catalog/services/" + offer + query).with(BookingApiTest.as(me, "consumer"))).andExpect(status().isOk()).andReturn());
    }

    private void completedWithReview(String offer, String specialistId, int rating, boolean published) {
        String booking = UUID.randomUUID().toString();
        jdbc.sql("INSERT INTO booking_request(id, offer_id, partner_id, consumer_subject, slot_start, street, apartment, status, idempotency_key, specialist_id)"
                + " SELECT CAST(:b AS uuid), id, partner_id, :b, current_timestamp, 'Test street', '1', 'completed', :b, CAST(:sp AS uuid) FROM service_offer WHERE id = CAST(:o AS uuid)")
                .param("b", booking).param("o", offer).param("sp", specialistId).update();
        jdbc.sql("INSERT INTO review(id, booking_id, consumer_subject, rating, published) VALUES (CAST(:r AS uuid), CAST(:b AS uuid), :b, :rating, :p)")
                .param("r", UUID.randomUUID().toString()).param("b", booking).param("rating", rating).param("p", published).update();
    }

    private static final String FULL = """
            {"titleKk":"Араластырғышты орнату","titleEn":"Faucet installation","summaryKk":"Орнату","summaryEn":"Install and connect",
             "priceType":"fixed","warrantyMonths":12,
             "works":[{"titleRu":"Демонтаж старого смесителя","titleKk":"Ескісін алу","titleEn":"Remove the old faucet"},{"titleRu":"Проверка на протечки"}]}""";

    @Test void detailsAreLocalisedAndBuiltFromStoredData() throws Exception {
        String biz = partner(), city = isolatedCity(), me = consumerIn(city);
        String offer = offer(biz, city, "Установка смесителя", 6000);
        content(biz, offer, FULL);
        String master = specialist(biz, "Алмат Сериков");
        mvc.perform(put("/api/v1/partner/specialists/" + master + "/profile").with(BookingApiTest.as(biz, "business")).contentType(JSON)
                .content("{\"specialtyRu\":\"Сантехник\",\"specialtyEn\":\"Plumber\",\"experienceYears\":5}")).andExpect(status().isNoContent());
        link(biz, offer, master);

        JsonNode ru = details(me, offer, "");
        assertThat(ru.get("title").asString()).isEqualTo("Установка смесителя");
        assertThat(ru.get("price").get("type").asString()).isEqualTo("fixed");
        assertThat(ru.get("price").get("amount").asInt()).isEqualTo(6000);
        assertThat(ru.get("price").get("currency").asString()).isEqualTo("KZT");
        assertThat(ru.get("benefits").size()).isEqualTo(3);
        assertThat(ru.get("benefits").get(0).get("type").asString()).isEqualTo("warranty");
        assertThat(ru.get("benefits").get(0).get("months").asInt()).isEqualTo(12);
        assertThat(ru.get("included").get(0).get("title").asString()).isEqualTo("Демонтаж старого смесителя");
        assertThat(ru.get("included").size()).isEqualTo(2);
        assertThat(ru.get("rating").isNull()).isTrue();
        assertThat(ru.get("reviewCount").asInt()).isZero();
        assertThat(ru.get("favorite").asBoolean()).isFalse();
        assertThat(ru.get("order").get("available").asBoolean()).isTrue();
        assertThat(ru.get("specialist").get("name").asString()).isEqualTo("Алмат С.");
        assertThat(ru.get("specialist").get("specialty").asString()).isEqualTo("Сантехник");
        assertThat(ru.get("specialist").get("experienceYears").asInt()).isEqualTo(5);
        assertThat(ru.get("specialist").get("verified").asBoolean()).as("no verification without Control").isFalse();

        JsonNode kk = details(me, offer, "?lang=kk");
        assertThat(kk.get("title").asString()).isEqualTo("Араластырғышты орнату");
        assertThat(kk.get("included").get(0).get("title").asString()).isEqualTo("Ескісін алу");
        assertThat(kk.get("included").get(1).get("title").asString()).as("missing translation falls back to Russian").isEqualTo("Проверка на протечки");
        JsonNode en = details(me, offer, "?lang=en");
        assertThat(en.get("title").asString()).isEqualTo("Faucet installation");
        assertThat(en.get("specialist").get("specialty").asString()).isEqualTo("Plumber");
        mvc.perform(get("/api/v1/me/catalog/services/" + offer + "?lang=xx").with(BookingApiTest.as(me, "consumer"))).andExpect(status().isBadRequest());

        mvc.perform(put("/api/v1/control/specialists/" + master + "/verification").with(BookingApiTest.as(biz, "business")).contentType(JSON).content("{\"verified\":true}"))
                .andExpect(status().isForbidden());
        mvc.perform(put("/api/v1/control/specialists/" + master + "/verification").with(BookingApiTest.control()).contentType(JSON).content("{\"verified\":true}"))
                .andExpect(status().isNoContent());
        assertThat(details(me, offer, "").get("specialist").get("verified").asBoolean()).isTrue();

        // repeating the content replacement changes nothing; a shorter list deactivates the rest
        content(biz, offer, FULL);
        assertThat(details(me, offer, "").get("included").size()).isEqualTo(2);
        content(biz, offer, "{\"priceType\":\"fixed\",\"works\":[{\"titleRu\":\"Одна работа\"}]}");
        JsonNode one = details(me, offer, "");
        assertThat(one.get("included").size()).isEqualTo(1);
        assertThat(one.get("benefits").size()).as("no warranty stored means no warranty benefit").isEqualTo(2);
    }

    @Test void priceTypesAndBenefitsFollowTheStoredTerms() throws Exception {
        String biz = partner(), city = isolatedCity(), me = consumerIn(city);
        String from = offer(biz, city, "От", 5000);
        JsonNode f = details(me, from, "");
        assertThat(f.get("price").get("type").asString()).isEqualTo("from");
        assertThat(f.get("price").get("amount").asInt()).isEqualTo(5000);
        assertThat(f.get("benefits").size()).as("no warranty without stored months").isEqualTo(2);
        for (String type : new String[] {"negotiable", "after_diagnostics"}) {
            String o = offer(biz, city, type, 100);
            content(biz, o, "{\"priceType\":\"" + type + "\",\"works\":[]}");
            JsonNode d = details(me, o, "");
            assertThat(d.get("price").get("type").asString()).isEqualTo(type);
            assertThat(d.get("price").get("amount").isNull()).isTrue();
            assertThat(d.get("benefits").toString()).doesNotContain("transparent_price");
        }
        mvc.perform(put("/api/v1/partner/services/" + from + "/content").with(BookingApiTest.as(biz, "business")).contentType(JSON).content("{\"priceType\":\"free\",\"works\":[]}"))
                .andExpect(status().isBadRequest());
        // the legacy "included" text stays visible for services without work rows
        String legacy = body(mvc.perform(post("/api/v1/partner/services").with(BookingApiTest.as(biz, "business")).contentType(JSON)
                .content("{\"city\":\"" + city + "\",\"title\":\"L\",\"summary\":\"S\",\"categoryId\":\"3f1c0001-0000-4000-8000-000000000001\",\"priceFrom\":1,\"masterName\":\"M\",\"included\":[\"Первое\",\"Второе\"]}"))
                .andExpect(status().isCreated()).andReturn()).get("id").asString();
        assertThat(details(me, legacy, "").get("included").size()).isEqualTo(2);
        // a null work item is a validation error, not a server error
        mvc.perform(put("/api/v1/partner/services/" + legacy + "/content").with(BookingApiTest.as(biz, "business")).contentType(JSON).content("{\"priceType\":\"from\",\"works\":[null]}"))
                .andExpect(status().isBadRequest());
        // once the partner explicitly replaces the works with none, the legacy text no longer comes back
        content(biz, legacy, "{\"priceType\":\"from\",\"works\":[]}");
        assertThat(details(me, legacy, "").get("included").size()).isZero();
    }

    @Test void ratingsCountOnlyPublishedReviewsAndServiceAndMasterAreSeparate() throws Exception {
        String biz = partner(), city = isolatedCity(), me = consumerIn(city);
        String offer = offer(biz, city, "Рейтинг", 1000), other = offer(biz, city, "Другая", 1000);
        String master = specialist(biz, "Мастер Иванов");
        link(biz, offer, master);
        completedWithReview(offer, master, 5, true);
        completedWithReview(offer, master, 4, true);
        completedWithReview(offer, master, 1, false);   // unpublished: invisible
        completedWithReview(other, master, 3, true);    // another service of the same master: counts for the master only
        JsonNode d = details(me, offer, "");
        assertThat(d.get("rating").asDouble()).isEqualTo(4.5);
        assertThat(d.get("reviewCount").asInt()).isEqualTo(2);
        assertThat(d.get("specialist").get("rating").asDouble()).isEqualTo(4.0);
        assertThat(d.get("specialist").get("reviewCount").asInt()).isEqualTo(3);
    }

    @Test void recommendedMasterIsDeterministicAndOnlyAmongActiveLinkedOnShiftSpecialists() throws Exception {
        String biz = partner(), city = isolatedCity(), me = consumerIn(city);
        String offer = offer(biz, city, "Выбор", 1000);
        assertThat(details(me, offer, "").get("specialist").isNull()).as("no master, no invented master").isTrue();
        String weak = specialist(biz, "Первый Мастер"), strong = specialist(biz, "Второй Мастер"), unlinked = specialist(biz, "Третий Мастер");
        link(biz, offer, weak);
        link(biz, offer, strong);
        completedWithReview(offer, weak, 3, true);
        completedWithReview(offer, strong, 5, true);
        completedWithReview(offer, unlinked, 5, true);
        assertThat(details(me, offer, "").get("specialist").get("id").asString()).isEqualTo(strong);
        jdbc.sql("UPDATE specialist SET available = false WHERE id = CAST(:id AS uuid)").param("id", strong).update();
        assertThat(details(me, offer, "").get("specialist").get("id").asString()).as("off shift").isEqualTo(weak);
        jdbc.sql("UPDATE specialist SET active = false WHERE id = CAST(:id AS uuid)").param("id", weak).update();
        assertThat(details(me, offer, "").get("specialist").isNull()).as("inactive").isTrue();
        jdbc.sql("UPDATE specialist SET active = true WHERE id = CAST(:id AS uuid)").param("id", weak).update();
        mvc.perform(delete("/api/v1/partner/services/" + offer + "/specialists/" + weak).with(BookingApiTest.as(biz, "business"))).andExpect(status().isNoContent());
        assertThat(details(me, offer, "").get("specialist").isNull()).as("unlinked").isTrue();
        // a specialist of another partner cannot be linked
        String other = partner();
        String foreign = specialist(other, "Чужой Мастер");
        mvc.perform(put("/api/v1/partner/services/" + offer + "/specialists/" + foreign).with(BookingApiTest.as(biz, "business"))).andExpect(status().isNotFound());
    }

    @Test void galleryIsOrderedRevisionedAndShowsOnlyConfirmedImages() throws Exception {
        String biz = partner(), city = isolatedCity(), me = consumerIn(city);
        String offer = offer(biz, city, "Галерея", 1000);
        assertThat(details(me, offer, "").get("gallery").size()).isZero();
        String[] revisions = new String[2];
        for (int i = 0; i < 2; i++) {
            JsonNode up = body(mvc.perform(post("/api/v1/partner/services/" + offer + "/gallery").with(BookingApiTest.as(biz, "business")).contentType(JSON).content(IMAGE))
                    .andExpect(status().isOk()).andReturn());
            revisions[i] = up.get("revision").asString();
            String confirm = "{\"contentType\":\"image/jpeg\",\"sizeBytes\":1000,\"revision\":\"" + revisions[i] + "\"}";
            mvc.perform(post("/api/v1/partner/services/" + offer + "/gallery/confirm").with(BookingApiTest.as(biz, "business")).contentType(JSON).content(confirm))
                    .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("not_uploaded"));
            assertThat(details(me, offer, "").get("gallery").size()).as("not visible before storage has the object").isEqualTo(i);
            STORED.add("catalog/services/" + offer + "/gallery/" + revisions[i]);
            mvc.perform(post("/api/v1/partner/services/" + offer + "/gallery/confirm").with(BookingApiTest.as(biz, "business")).contentType(JSON).content(confirm)).andExpect(status().isNoContent());
            mvc.perform(post("/api/v1/partner/services/" + offer + "/gallery/confirm").with(BookingApiTest.as(biz, "business")).contentType(JSON).content(confirm)).andExpect(status().isNoContent());
        }
        JsonNode gallery = details(me, offer, "").get("gallery");
        assertThat(gallery.size()).isEqualTo(2);
        assertThat(gallery.get(0).get("primary").asBoolean()).isTrue();
        assertThat(gallery.get(1).get("primary").asBoolean()).isFalse();
        assertThat(gallery.get(0).get("revision").asString()).isEqualTo(revisions[0]);
        assertThat(gallery.get(0).get("url").asString()).isEqualTo("https://storage.test/view/catalog/services/" + offer + "/gallery/" + revisions[0]);
        assertThat(gallery.get(0).get("available").asBoolean()).isTrue();
        // another partner cannot add to it
        String intruder = partner();
        mvc.perform(post("/api/v1/partner/services/" + offer + "/gallery").with(BookingApiTest.as(intruder, "business")).contentType(JSON).content(IMAGE)).andExpect(status().isNotFound());
        mvc.perform(put("/api/v1/partner/services/" + offer + "/content").with(BookingApiTest.as(intruder, "business")).contentType(JSON).content(FULL)).andExpect(status().isNotFound());
        mvc.perform(post("/api/v1/partner/services/" + offer + "/gallery").with(BookingApiTest.as(biz, "business")).contentType(JSON)
                .content("{\"contentType\":\"image/gif\",\"sizeBytes\":10}")).andExpect(status().isBadRequest());
    }

    @Test void partnerGalleryReadSideListsCoverAndHidesImages() throws Exception {
        String biz = partner(), city = isolatedCity(), me = consumerIn(city);
        String offer = offer(biz, city, "Партнёрская галерея", 1000);
        JsonNode up = body(mvc.perform(post("/api/v1/partner/services/" + offer + "/gallery").with(BookingApiTest.as(biz, "business")).contentType(JSON).content(IMAGE))
                .andExpect(status().isOk()).andReturn());
        String revision = up.get("revision").asString();
        STORED.add("catalog/services/" + offer + "/gallery/" + revision);
        mvc.perform(post("/api/v1/partner/services/" + offer + "/gallery/confirm").with(BookingApiTest.as(biz, "business")).contentType(JSON)
                        .content("{\"contentType\":\"image/jpeg\",\"sizeBytes\":1000,\"revision\":\"" + revision + "\"}"))
                .andExpect(status().isNoContent());
        // read side: the owning partner lists the confirmed row with a short-lived URL
        JsonNode gallery = body(mvc.perform(get("/api/v1/partner/services/" + offer + "/gallery").with(BookingApiTest.as(biz, "business")))
                .andExpect(status().isOk()).andReturn());
        assertThat(gallery.size()).isEqualTo(1);
        assertThat(gallery.get(0).get("available").asBoolean()).isTrue();
        assertThat(gallery.get(0).get("url").asString()).isEqualTo("https://storage.test/view/catalog/services/" + offer + "/gallery/" + revision);
        String imageId = gallery.get(0).get("id").asString();
        // the partner service list carries the same cover
        JsonNode services = body(mvc.perform(get("/api/v1/partner/services").with(BookingApiTest.as(biz, "business"))).andExpect(status().isOk()).andReturn());
        assertThat(services).anySatisfy(s -> {
            if (s.get("id").asString().equals(offer)) {
                assertThat(s.get("imageUrl").asString()).isEqualTo("https://storage.test/view/catalog/services/" + offer + "/gallery/" + revision);
            }
        });
        // isolation: another partner gets 404, a consumer 403
        String intruder = partner();
        mvc.perform(get("/api/v1/partner/services/" + offer + "/gallery").with(BookingApiTest.as(intruder, "business"))).andExpect(status().isNotFound());
        mvc.perform(get("/api/v1/partner/services/" + offer + "/gallery").with(BookingApiTest.as(me, "consumer"))).andExpect(status().isForbidden());
        // soft-hide: consumer details no longer show it, the partner row stays with available=false; repeat is idempotent
        mvc.perform(delete("/api/v1/partner/services/" + offer + "/gallery/" + imageId).with(BookingApiTest.as(biz, "business")))
                .andExpect(status().isNoContent());
        mvc.perform(delete("/api/v1/partner/services/" + offer + "/gallery/" + imageId).with(BookingApiTest.as(biz, "business")))
                .andExpect(status().isNoContent());
        assertThat(details(me, offer, "").get("gallery").size()).isZero();
        JsonNode after = body(mvc.perform(get("/api/v1/partner/services/" + offer + "/gallery").with(BookingApiTest.as(biz, "business")))
                .andExpect(status().isOk()).andReturn());
        assertThat(after.size()).isEqualTo(1);
        assertThat(after.get(0).get("available").asBoolean()).isFalse();
        mvc.perform(delete("/api/v1/partner/services/" + offer + "/gallery/" + UUID.randomUUID()).with(BookingApiTest.as(biz, "business")))
                .andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("gallery_image_not_found"));
        mvc.perform(delete("/api/v1/partner/services/" + offer + "/gallery/" + imageId).with(BookingApiTest.as(intruder, "business")))
                .andExpect(status().isNotFound());
    }

    @Test void legacyCoverBecomesTheSingleGalleryImage() throws Exception {
        String biz = partner(), city = isolatedCity(), me = consumerIn(city);
        String offer = offer(biz, city, "Обложка", 1000);
        jdbc.sql("UPDATE service_offer SET image_key = :k WHERE id = CAST(:id AS uuid)").param("k", "catalog/services/" + offer + "/abcdefabcdef").param("id", offer).update();
        JsonNode g = details(me, offer, "").get("gallery");
        assertThat(g.size()).isEqualTo(1);
        assertThat(g.get(0).get("primary").asBoolean()).isTrue();
        assertThat(g.get(0).get("revision").asString()).isEqualTo("abcdefabcdef");
    }

    @Test void availabilityCityFavouritesAndAccessControl() throws Exception {
        String biz = partner(), city = isolatedCity(), me = consumerIn(city), stranger = consumerIn(city);
        String offer = offer(biz, city, "Доступ", 1000);
        mvc.perform(put("/api/v1/me/favorites/" + offer).with(BookingApiTest.as(me, "consumer"))).andExpect(status().isNoContent());
        assertThat(details(me, offer, "").get("favorite").asBoolean()).isTrue();
        assertThat(details(stranger, offer, "").get("favorite").asBoolean()).as("favourites are per account").isFalse();

        String elsewhere = isolatedCity();
        JsonNode other = details(me, offer, "?city=" + elsewhere);
        assertThat(other.get("order").get("available").asBoolean()).isFalse();
        assertThat(other.get("order").get("reason").asString()).isEqualTo("other_city");
        assertThat(other.get("specialist").isNull()).isTrue();
        mvc.perform(get("/api/v1/me/catalog/services/" + offer + "?city=no-such-city").with(BookingApiTest.as(me, "consumer"))).andExpect(status().isNotFound());
        mvc.perform(get("/api/v1/me/catalog/services/" + offer + "?city=BAD").with(BookingApiTest.as(me, "consumer"))).andExpect(status().isBadRequest());

        jdbc.sql("UPDATE service_offer SET active = false WHERE id = CAST(:id AS uuid)").param("id", offer).update();
        mvc.perform(get("/api/v1/me/catalog/services/" + offer).with(BookingApiTest.as(me, "consumer"))).andExpect(status().isNotFound());
        mvc.perform(get("/api/v1/me/catalog/services/" + UUID.randomUUID()).with(BookingApiTest.as(me, "consumer"))).andExpect(status().isNotFound());

        // Guest Mode: details are a public read; the offer above is inactive, so every caller sees the same 404.
        mvc.perform(get("/api/v1/me/catalog/services/" + offer)).andExpect(status().isNotFound());
        for (String role : new String[] {"business", "pro"}) {
            mvc.perform(get("/api/v1/me/catalog/services/" + offer).with(BookingApiTest.as("x-" + role, role))).andExpect(status().isNotFound());
        }
        mvc.perform(put("/api/v1/partner/services/" + offer + "/content").with(BookingApiTest.as(me, "consumer")).contentType(JSON).content(FULL)).andExpect(status().isForbidden());
    }

    private JsonNode list(String me, String query) throws Exception {
        return body(mvc.perform(get("/api/v1/me/catalog/services" + query).with(BookingApiTest.as(me, "consumer"))).andExpect(status().isOk()).andReturn());
    }

    private static List<String> ids(JsonNode page) {
        List<String> out = new java.util.ArrayList<>();
        page.get("items").forEach(i -> out.add(i.get("id").asString()));
        return out;
    }

    private JsonNode search(String me, String text, String lang) throws Exception {
        return body(mvc.perform(get("/api/v1/me/catalog/services").param("query", text).param("lang", lang).with(BookingApiTest.as(me, "consumer")))
                .andExpect(status().isOk()).andReturn());
    }

    private String offerIn(String biz, String city, String title, int price, String categoryId) throws Exception {
        return body(mvc.perform(post("/api/v1/partner/services").with(BookingApiTest.as(biz, "business")).contentType(JSON)
                .content("{\"city\":\"" + city + "\",\"title\":\"" + title + "\",\"summary\":\"Описание " + title + "\",\"categoryId\":\"3f1c0001-0000-4000-8000-000000000001\",\"priceFrom\":" + price
                        + ",\"masterName\":\"M\",\"categoryId\":\"" + categoryId + "\"}")).andExpect(status().isCreated()).andReturn()).get("id").asString();
    }

    @Test void categoryServicesListFiltersByCategoryCitySearchAndSort() throws Exception {
        String biz = partner(), city = isolatedCity(), other = isolatedCity(), me = consumerIn(city);
        List<String> categories = jdbc.sql("SELECT id::text FROM service_category WHERE active AND cities IS NULL ORDER BY id LIMIT 2").query(String.class).list();
        assertThat(categories).hasSize(2);
        String plumbing = categories.get(0), electrical = categories.get(1);
        String faucet = offerIn(biz, city, "Установка смесителя", 6000, plumbing);
        String toilet = offerIn(biz, city, "Установка унитаза", 15000, plumbing);
        String lamp = offerIn(biz, city, "Монтаж освещения", 5000, electrical);
        offerIn(biz, other, "Установка бойлера", 20000, plumbing);
        String retired = offerIn(biz, city, "Устранение засоров", 4000, plumbing);
        mvc.perform(post("/api/v1/partner/services/" + retired + "/deactivate").with(BookingApiTest.as(biz, "business"))).andExpect(status().isOk());
        content(biz, faucet, FULL);
        mvc.perform(put("/api/v1/me/favorites/" + toilet).with(BookingApiTest.as(me, "consumer"))).andExpect(status().isNoContent());

        JsonNode inCategory = list(me, "?categoryId=" + plumbing + "&sort=price_asc");
        assertThat(inCategory.get("items").size()).as("same city, same category, active only").isEqualTo(2);
        assertThat(inCategory.get("total").asInt()).isEqualTo(2);
        assertThat(inCategory.get("items").get(0).get("id").asString()).isEqualTo(faucet);
        assertThat(inCategory.get("items").get(1).get("id").asString()).isEqualTo(toilet);
        assertThat(inCategory.get("items").get(0).get("priceType").asString()).isEqualTo("fixed");
        assertThat(inCategory.get("items").get(0).get("rating").isNull()).isTrue();
        assertThat(inCategory.get("items").get(0).get("favorite").asBoolean()).isFalse();
        assertThat(inCategory.get("items").get(1).get("favorite").asBoolean()).isTrue();
        assertThat(ids(list(me, "?categoryId=" + plumbing + "&sort=price_desc"))).containsExactly(toilet, faucet);
        assertThat(ids(list(me, "?categoryId=" + electrical))).containsExactly(lamp);

        // price range filters over price_from (both bounds, open-ended bounds, empty range)
        assertThat(ids(list(me, "?categoryId=" + plumbing + "&minPrice=7000"))).containsExactly(toilet);
        assertThat(ids(list(me, "?categoryId=" + plumbing + "&maxPrice=10000"))).containsExactly(faucet);
        assertThat(list(me, "?categoryId=" + plumbing + "&minPrice=7000&maxPrice=10000").get("total").asInt()).isEqualTo(0);
        mvc.perform(get("/api/v1/me/catalog/services?minPrice=-1").with(BookingApiTest.as(me, "consumer"))).andExpect(status().isBadRequest());
        mvc.perform(get("/api/v1/me/catalog/services?minPrice=9000&maxPrice=1000").with(BookingApiTest.as(me, "consumer"))).andExpect(status().isBadRequest());
        mvc.perform(get("/api/v1/me/catalog/services?minRating=6").with(BookingApiTest.as(me, "consumer"))).andExpect(status().isBadRequest());

        // rating filter: published reviews only; unrated services drop out while the filter is set
        String reviewer = specialist(biz, "Фильтр Специалист");
        completedWithReview(faucet, reviewer, 5, true);
        assertThat(ids(list(me, "?minRating=4.5"))).containsExactly(faucet);
        assertThat(list(me, "?categoryId=" + plumbing + "&minRating=4.5").get("total").asInt()).isEqualTo(1);

        assertThat(list(me, "").get("items").size()).as("no category: every active service of the city").isEqualTo(3);
        JsonNode found = search(me, "унитаз", "ru");
        assertThat(ids(found)).containsExactly(toilet);
        assertThat(search(me, "faucet", "en").get("items").get(0).get("title").asString())
                .as("English title from the stored content").isEqualTo("Faucet installation");

        JsonNode firstPage = list(me, "?categoryId=" + plumbing + "&size=1");
        assertThat(firstPage.get("items").size()).isEqualTo(1);
        assertThat(firstPage.get("hasMore").asBoolean()).isTrue();
        assertThat(firstPage.get("total").asInt()).as("total ignores paging").isEqualTo(2);
        assertThat(list(me, "?categoryId=" + plumbing + "&size=1&page=1").get("hasMore").asBoolean()).isFalse();

        mvc.perform(get("/api/v1/me/catalog/services?sort=nope").with(BookingApiTest.as(me, "consumer"))).andExpect(status().isBadRequest());
        mvc.perform(get("/api/v1/me/catalog/services?size=101").with(BookingApiTest.as(me, "consumer"))).andExpect(status().isBadRequest());
        mvc.perform(get("/api/v1/me/catalog/services?city=nowhere-city").with(BookingApiTest.as(me, "consumer"))).andExpect(status().isNotFound());
        mvc.perform(get("/api/v1/me/catalog/services").with(BookingApiTest.as(biz, "business"))).andExpect(status().isOk());
        mvc.perform(get("/api/v1/me/catalog/services")).andExpect(status().isOk());
    }

    @Test void mastersAndCompaniesSearchUsesPublicNamesAndPublishedRatings() throws Exception {
        String biz = partner(), city = isolatedCity(), me = consumerIn(city);
        String offer = offer(biz, city, "Установка смесителя", 6000);
        String master = specialist(biz, "Алмат Сериков");
        jdbc.sql("UPDATE specialist SET specialty_ru = 'Сантехник', specialty_kk = 'Сантехник', specialty_en = 'Plumber', verified = true, experience_years = 7 WHERE id = CAST(:id AS uuid)")
                .param("id", master).update();
        String otherCityOffer = offer(biz, "almaty", "Другая услуга " + BookingApiTest.uid(), 1000);
        completedWithReview(offer, master, 5, true);
        completedWithReview(offer, master, 1, false); // unpublished: never counted

        // masters: public name only, published-only rating, own city only
        mvc.perform(get("/api/v1/me/catalog/masters").with(BookingApiTest.as(me, "consumer"))).andExpect(status().isOk())
                .andExpect(jsonPath("$.city").value(city))
                .andExpect(jsonPath("$.total").value(1))
                .andExpect(jsonPath("$.items[0].id").value(master))
                .andExpect(jsonPath("$.items[0].name").value("Алмат С."))
                .andExpect(jsonPath("$.items[0].specialty").value("Сантехник"))
                .andExpect(jsonPath("$.items[0].verified").value(true))
                .andExpect(jsonPath("$.items[0].experienceYears").value(7))
                .andExpect(jsonPath("$.items[0].rating").value(5.0))
                .andExpect(jsonPath("$.items[0].reviewCount").value(1));
        mvc.perform(get("/api/v1/me/catalog/masters?query=plumber").with(BookingApiTest.as(me, "consumer"))).andExpect(status().isOk())
                .andExpect(jsonPath("$.total").value(1));
        mvc.perform(get("/api/v1/me/catalog/masters?query=не-тaк").with(BookingApiTest.as(me, "consumer"))).andExpect(status().isOk())
                .andExpect(jsonPath("$.total").value(0));
        mvc.perform(get("/api/v1/me/catalog/masters?city=nowhere-city").with(BookingApiTest.as(me, "consumer"))).andExpect(status().isNotFound());
        mvc.perform(get("/api/v1/me/catalog/masters").with(BookingApiTest.as(biz, "business"))).andExpect(status().isOk());
        mvc.perform(get("/api/v1/me/catalog/masters")).andExpect(status().isOk());

        // deactivated specialists disappear from search
        jdbc.sql("UPDATE specialist SET active = false WHERE id = CAST(:id AS uuid)").param("id", master).update();
        mvc.perform(get("/api/v1/me/catalog/masters").with(BookingApiTest.as(me, "consumer"))).andExpect(status().isOk())
                .andExpect(jsonPath("$.total").value(0));

        // companies: the partner of this city's active offers, with its published rating and service count
        mvc.perform(get("/api/v1/me/catalog/companies").with(BookingApiTest.as(me, "consumer"))).andExpect(status().isOk())
                .andExpect(jsonPath("$.city").value(city))
                .andExpect(jsonPath("$.total").value(1))
                .andExpect(jsonPath("$.items[0].city").value(city))
                .andExpect(jsonPath("$.items[0].serviceCount").value(1))
                .andExpect(jsonPath("$.items[0].rating").value(5.0))
                .andExpect(jsonPath("$.items[0].reviewCount").value(1));
        mvc.perform(get("/api/v1/me/catalog/companies?query=nomatch-zzz").with(BookingApiTest.as(me, "consumer"))).andExpect(status().isOk())
                .andExpect(jsonPath("$.total").value(0));
        mvc.perform(get("/api/v1/me/catalog/companies").with(BookingApiTest.as(biz, "business"))).andExpect(status().isOk());
        // the same partner in almaty (where otherCityOffer lives) appears there with its own count
        mvc.perform(get("/api/v1/me/catalog/companies?city=almaty&query=" + biz).with(BookingApiTest.as(me, "consumer"))).andExpect(status().isOk())
                .andExpect(jsonPath("$.total").value(1))
                .andExpect(jsonPath("$.items[0].city").value("almaty"))
                .andExpect(jsonPath("$.items[0].serviceCount").value(1));
    }
}
