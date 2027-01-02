package com.zangar.homeservices;

import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.springframework.test.web.servlet.request.RequestPostProcessor;
import tools.jackson.databind.JsonNode;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** Home blocks, their management by Control, real price offers, history, repeat orders, masters and the cache. */
@SpringBootTest
@AutoConfigureMockMvc
class HomeManagementApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) {
        props(r);
        r.add("zangar.home.cache-ttl", () -> "PT10M"); // the cache is on here: Control's changes must still show at once
        r.add("zangar.control.bootstrap-super-admins", () -> "ctl");
    }

    private static final String[] KEYS = {"banners", "categories", "popular", "repeat", "offers", "masters", "seasonal", "recommended", "recent", "new"};

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    private final List<UUID> offersMade = new ArrayList<>();

    /** Offers are global rows ordered by id; switching the test's own ones off keeps tests independent. */
    @AfterEach void switchOffersOff() {
        offersMade.forEach(id -> jdbc.sql("UPDATE home_special_offer SET active = false WHERE id = :id").param("id", id).update());
    }

    private static RequestPostProcessor consumer(String sub) { return BookingApiTest.as(sub, "consumer"); }

    private static RequestPostProcessor control() { return BookingApiTest.control(); }

    private JsonNode json(ResultActions r) throws Exception {
        return BookingApiTest.JSON.readTree(r.andReturn().getResponse().getContentAsString());
    }

    private ResultActions send(MockHttpServletRequestBuilder request, RequestPostProcessor who, String body) throws Exception {
        return mvc.perform(request.with(who).contentType("application/json").content(body));
    }

    private String city() {
        StringBuilder sb = new StringBuilder("h-");
        for (char c : BookingApiTest.uid().replace("-", "").toCharArray()) sb.append((char) ('a' + Character.digit(c, 16)));
        String slug = sb.toString();
        jdbc.sql("INSERT INTO city(slug, name_ru, name_kk, name_en) VALUES (:s, :s, :s, :s)").param("s", slug).update();
        return slug;
    }

    private String partner() throws Exception {
        String sub = "biz-" + BookingApiTest.uid();
        send(post("/api/v1/control/partners"), control(), "{\"name\":\"Partner " + sub + "\",\"memberSubject\":\"" + sub + "\"}").andExpect(status().isCreated());
        send(post("/api/v1/partner/specialists"), BookingApiTest.as(sub, "business"), "{\"name\":\"Ерлан Садыков\"}").andExpect(status().isCreated());
        return sub;
    }

    private String service(String biz, String city, String title, int price) throws Exception {
        return json(send(post("/api/v1/partner/services"), BookingApiTest.as(biz, "business"),
                "{\"city\":\"" + city + "\",\"title\":\"" + title + "\",\"summary\":\"S\",\"categoryId\":\"3f1c0001-0000-4000-8000-000000000001\",\"priceFrom\":" + price + ",\"masterName\":\"M\"}")
                .andExpect(status().isCreated())).get("id").asString();
    }

    private void fixedPrice(String service) {
        jdbc.sql("UPDATE service_offer SET price_type = 'fixed' WHERE id = CAST(:id AS uuid)").param("id", service).update();
    }

    private String order(String me, String service, int day) throws Exception {
        return json(send(post("/api/v1/booking-requests").header("Idempotency-Key", "k-" + BookingApiTest.uid()), consumer(me),
                "{\"serviceId\":\"" + service + "\",\"slot\":\"" + BookingApiTest.slot(day, 10) + "\",\"street\":\"ул. Абая 10\",\"apartment\":\"1\"}")
                .andExpect(status().isCreated())).get("id").asString();
    }

    private JsonNode home(String city, RequestPostProcessor who) throws Exception {
        MockHttpServletRequestBuilder request = get("/api/v1/me/home").param("city", city);
        return json(mvc.perform(who == null ? request : request.with(who)).andExpect(status().isOk()));
    }

    private static List<String> ids(JsonNode list, String field) {
        List<String> out = new ArrayList<>();
        list.forEach(n -> out.add(n.get(field).asString()));
        return out;
    }

    private static String layout(List<String> keys, String disabled, int popularLimit) {
        StringBuilder sb = new StringBuilder("{\"sections\":[");
        for (int i = 0; i < keys.size(); i++) {
            String k = keys.get(i);
            sb.append(i == 0 ? "" : ",").append("{\"key\":\"").append(k).append("\",\"enabled\":").append(!k.equals(disabled))
                    .append(",\"limit\":").append(k.equals("popular") ? popularLimit : 8).append('}');
        }
        return sb.append("]}").toString();
    }

    @Test void layoutDefaultsToTheReferenceOrderAndACityCanOverrideIt() throws Exception {
        String city = city();
        String other = city();
        assertThat(ids(home(city, null).get("sections"), "key")).containsExactly(KEYS);

        List<String> reordered = new ArrayList<>(List.of(KEYS));
        java.util.Collections.swap(reordered, 0, 2);
        send(put("/api/v1/control/home/sections").param("city", city), control(), layout(reordered, "masters", 3))
                .andExpect(status().isOk()).andExpect(jsonPath("$.overridden").value(true)).andExpect(jsonPath("$.sections[0].key").value("popular"));

        JsonNode mine = home(city, null);
        assertThat(ids(mine.get("sections"), "key")).startsWith("popular", "categories", "banners").doesNotContain("masters");
        assertThat(mine.get("sections").get(0).get("limit").asInt()).isEqualTo(3);
        assertThat(ids(home(other, null).get("sections"), "key")).containsExactly(KEYS);

        mvc.perform(delete("/api/v1/control/home/sections").param("city", city).with(control())).andExpect(status().isNoContent());
        assertThat(ids(home(city, null).get("sections"), "key")).containsExactly(KEYS);
        mvc.perform(get("/api/v1/control/home/sections").param("city", city).with(control()))
                .andExpect(jsonPath("$.overridden").value(false)).andExpect(jsonPath("$.sections.length()").value(10));
    }

    @Test void aBlockOutsideItsPublicationPeriodIsHidden() throws Exception {
        String city = city();
        String future = OffsetDateTime.now().plusDays(2).toString();
        StringBuilder body = new StringBuilder("{\"sections\":[");
        for (int i = 0; i < KEYS.length; i++) {
            body.append(i == 0 ? "" : ",").append("{\"key\":\"").append(KEYS[i]).append("\",\"enabled\":true,\"limit\":4")
                    .append(KEYS[i].equals("categories") ? ",\"startsAt\":\"" + future + "\"" : "").append('}');
        }
        send(put("/api/v1/control/home/sections").param("city", city), control(), body.append("]}").toString()).andExpect(status().isOk());
        JsonNode view = home(city, null);
        assertThat(ids(view.get("sections"), "key")).doesNotContain("categories");
        assertThat(view.get("categories")).isEmpty();
    }

    @Test void layoutRejectsIncompleteOrUnauthorizedChanges() throws Exception {
        send(put("/api/v1/control/home/sections"), control(), layout(List.of("banners", "popular"), "", 4))
                .andExpect(status().isBadRequest()).andExpect(jsonPath("$.code").value("validation_failed"));
        send(put("/api/v1/control/home/sections").param("city", "no-such-city"), control(), layout(List.of(KEYS), "", 4))
                .andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("city_not_found"));
        send(put("/api/v1/control/home/sections"), consumer("c"), layout(List.of(KEYS), "", 4)).andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/control/home/sections").with(consumer("c"))).andExpect(status().isForbidden());
    }

    @Test void popularIsBuiltFromOrdersAndNewServicesFromCreation() throws Exception {
        String biz = partner();
        String city = city();
        String never = service(biz, city, "Без заказов " + BookingApiTest.uid(), 1000);
        String once = service(biz, city, "Один заказ " + BookingApiTest.uid(), 2000);
        String twice = service(biz, city, "Два заказа " + BookingApiTest.uid(), 3000);
        order("a-" + BookingApiTest.uid(), once, 9);
        order("b-" + BookingApiTest.uid(), twice, 9);
        order("c-" + BookingApiTest.uid(), twice, 10);
        JsonNode view = home(city, null);
        assertThat(ids(view.get("popular"), "id")).containsExactly(twice, once);
        assertThat(ids(view.get("newServices"), "id")).containsExactly(twice, once).hasSize(2);
        mvc.perform(get("/api/v1/me/home/sections/new").param("city", city).param("size", "2").param("page", "1"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.items[0].id").value(never)).andExpect(jsonPath("$.hasMore").value(false));
        mvc.perform(get("/api/v1/me/home/sections/popular").param("city", city).param("size", "1"))
                .andExpect(jsonPath("$.items[0].id").value(twice)).andExpect(jsonPath("$.hasMore").value(true));
        mvc.perform(get("/api/v1/me/home/sections/banners").param("city", city)).andExpect(status().isNotFound());
        mvc.perform(get("/api/v1/me/home/sections/popular").param("city", city).param("size", "21")).andExpect(status().isBadRequest());
    }

    private String collection(String section, String city, String title, String... services) {
        return "{\"section\":\"" + section + "\",\"city\":\"" + city + "\",\"titleRu\":\"" + title + "\",\"titleKk\":\"" + title
                + "\",\"titleEn\":\"" + title + "\",\"serviceIds\":[\"" + String.join("\",\"", services) + "\"]}";
    }

    @Test void curatedCollectionsFillSeasonalAndRecommendedForTheirCity() throws Exception {
        String biz = partner();
        String city = city();
        String other = city();
        String first = service(biz, city, "Обслуживание кондиционера " + BookingApiTest.uid(), 8000);
        String second = service(biz, city, "Утепление окон " + BookingApiTest.uid(), 6000);
        assertThat(home(city, null).get("seasonal")).isEmpty();

        String id = json(send(post("/api/v1/control/home/collections"), control(), collection("seasonal", city, "Зима", second, first))
                .andExpect(status().isCreated())).get("id").asString();
        JsonNode view = home(city, null);
        assertThat(ids(view.get("seasonal"), "id")).containsExactly(second, first);
        assertThat(view.get("sections").valueStream().filter(s -> s.get("key").asString().equals("seasonal")).findFirst().orElseThrow()
                .get("title").asString()).isEqualTo("Зима");
        assertThat(home(other, null).get("seasonal")).isEmpty();

        send(put("/api/v1/control/home/collections/" + id), control(),
                collection("seasonal", city, "Зима", second).replace("\"serviceIds\"", "\"active\":false,\"serviceIds\""))
                .andExpect(status().isOk());
        assertThat(home(city, null).get("seasonal")).isEmpty();

        send(post("/api/v1/control/home/collections"), control(), collection("recommended", other, "X", first))
                .andExpect(status().isUnprocessableEntity()).andExpect(jsonPath("$.code").value("service_city_mismatch"));
        send(post("/api/v1/control/home/collections"), control(), collection("recommended", city, "X", UUID.randomUUID().toString()))
                .andExpect(status().isUnprocessableEntity()).andExpect(jsonPath("$.code").value("service_not_found"));
        send(post("/api/v1/control/home/collections"), control(), "{\"section\":\"recommended\",\"titleRu\":\"Только RU\",\"serviceIds\":[]}")
                .andExpect(status().isBadRequest());
    }

    private String offer(String service, int percent, OffsetDateTime from, OffsetDateTime to) {
        return "{\"serviceId\":\"" + service + "\",\"percent\":" + percent + ",\"startsAt\":\"" + from + "\",\"endsAt\":\"" + to
                + "\",\"partnerAgreement\":\"Test agreement\"}";
    }

    @Test void aSpecialOfferReallyLowersThePriceEverywhereIncludingTheOrder() throws Exception {
        String biz = partner();
        String city = city();
        String service = service(biz, city, "Установка кондиционера " + BookingApiTest.uid(), 20000);
        OffsetDateTime now = OffsetDateTime.now();
        send(post("/api/v1/control/home/offers"), control(), offer(service, 10, now.minusHours(1), now.plusDays(1)))
                .andExpect(status().isUnprocessableEntity()).andExpect(jsonPath("$.code").value("discount_requires_fixed_price"));
        fixedPrice(service);
        JsonNode saved = json(send(post("/api/v1/control/home/offers"), control(), offer(service, 10, now.minusHours(1), now.plusDays(1)))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.discountedPrice").value(18000)).andExpect(jsonPath("$.live").value(true)));
        offersMade.add(UUID.fromString(saved.get("id").asString()));
        send(post("/api/v1/control/home/offers"), control(), offer(service, 20, now, now.plusDays(2)))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("offer_overlap"));

        JsonNode special = home(city, null).get("specialOffers");
        assertThat(special.size()).isEqualTo(1);
        assertThat(special.get(0).get("percent").asInt()).isEqualTo(10);
        assertThat(special.get(0).get("priceFrom").asInt()).isEqualTo(18000);
        assertThat(special.get(0).get("originalPrice").asInt()).isEqualTo(20000);
        mvc.perform(get("/api/v1/services/" + service)).andExpect(jsonPath("$.priceFrom").value(18000));
        mvc.perform(get("/api/v1/me/catalog/services/" + service)).andExpect(jsonPath("$.price.amount").value(18000));
        mvc.perform(get("/api/v1/me/catalog/services").param("city", city)).andExpect(jsonPath("$.items[0].priceFrom").value(18000));
        // the partner's own editor keeps the base price
        mvc.perform(get("/api/v1/partner/services").with(BookingApiTest.as(biz, "business"))).andExpect(jsonPath("$[0].priceFrom").value(20000));

        String me = "buyer-" + BookingApiTest.uid();
        String booking = order(me, service, 9);
        assertThat(jdbc.sql("SELECT price_from FROM booking_request WHERE id = CAST(:id AS uuid)").param("id", booking).query(Integer.class).single())
                .isEqualTo(18000);

        // ended offer: the price returns, the placed order keeps what was agreed
        send(put("/api/v1/control/home/offers/" + saved.get("id").asString()), control(),
                offer(service, 10, now.minusDays(2), now.minusDays(1))).andExpect(status().isOk()).andExpect(jsonPath("$.live").value(false));
        assertThat(home(city, null).get("specialOffers")).isEmpty();
        mvc.perform(get("/api/v1/services/" + service)).andExpect(jsonPath("$.priceFrom").value(20000));
        assertThat(jdbc.sql("SELECT price_from FROM booking_request WHERE id = CAST(:id AS uuid)").param("id", booking).query(Integer.class).single())
                .isEqualTo(18000);
    }

    @Test void recentlyViewedIsPerCustomerAndGuestsSendTheirOwn() throws Exception {
        String biz = partner();
        String city = city();
        String first = service(biz, city, "Первая " + BookingApiTest.uid(), 1000);
        String second = service(biz, city, "Вторая " + BookingApiTest.uid(), 2000);
        String me = "v-" + BookingApiTest.uid();
        mvc.perform(post("/api/v1/me/catalog/services/" + first + "/view").with(consumer(me))).andExpect(status().isNoContent());
        mvc.perform(post("/api/v1/me/catalog/services/" + second + "/view").with(consumer(me))).andExpect(status().isNoContent());
        mvc.perform(post("/api/v1/me/catalog/services/" + first + "/view").with(consumer(me))).andExpect(status().isNoContent());
        assertThat(ids(home(city, consumer(me)).get("recentlyViewed"), "id")).containsExactly(first, second);
        assertThat(home(city, consumer("v-" + BookingApiTest.uid())).get("recentlyViewed")).isEmpty();
        mvc.perform(get("/api/v1/me/home").param("city", city).param("recent", second, first, UUID.randomUUID().toString()))
                .andExpect(jsonPath("$.recentlyViewed[0].id").value(second)).andExpect(jsonPath("$.recentlyViewed[1].id").value(first));
        mvc.perform(post("/api/v1/me/catalog/services/" + first + "/view")).andExpect(status().isUnauthorized());
        mvc.perform(post("/api/v1/me/catalog/services/" + UUID.randomUUID() + "/view").with(consumer(me))).andExpect(status().isNotFound());
    }

    @Test void repeatOrdersListTheCustomersCompletedServicesOnly() throws Exception {
        String biz = partner();
        String city = city();
        String service = service(biz, city, "Установка смесителя " + BookingApiTest.uid(), 6000);
        String me = "r-" + BookingApiTest.uid();
        String booking = order(me, service, 9);
        assertThat(home(city, consumer(me)).get("repeatOrders")).isEmpty();
        jdbc.sql("UPDATE booking_request SET status = 'completed' WHERE id = CAST(:id AS uuid)").param("id", booking).update();
        JsonNode repeat = home(city, consumer(me)).get("repeatOrders");
        assertThat(ids(repeat, "serviceId")).containsExactly(service);
        assertThat(repeat.get(0).get("orderId").asString()).isEqualTo(booking);
        assertThat(home(city, null).get("repeatOrders")).isEmpty();
    }

    @Test void mastersOfTheCityShowOnlyPublishedRatingsAndOpenTheirServices() throws Exception {
        String biz = partner();
        String city = city();
        String service = service(biz, city, "Сантехника " + BookingApiTest.uid(), 5000);
        JsonNode masters = home(city, null).get("masters");
        assertThat(masters.size()).isEqualTo(1);
        assertThat(masters.get(0).get("name").asString()).isEqualTo("Ерлан С.");
        assertThat(masters.get(0).get("rating").isNull()).isTrue();
        mvc.perform(get("/api/v1/me/catalog/masters/" + masters.get(0).get("id").asString()).param("city", city))
                .andExpect(status().isOk()).andExpect(jsonPath("$.services[0].id").value(service)).andExpect(jsonPath("$.master.reviewCount").value(0));
        mvc.perform(get("/api/v1/me/catalog/masters/" + UUID.randomUUID()).param("city", city)).andExpect(status().isNotFound());
        assertThat(home(city(), null).get("masters")).isEmpty();

        // a marked master leads the block and is remembered for this customer only (a fresh city: nothing cached yet)
        send(post("/api/v1/partner/specialists"), BookingApiTest.as(biz, "business"), "{\"name\":\"Яков Пак\"}").andExpect(status().isCreated());
        String next = city();
        service(biz, next, "Электрика " + BookingApiTest.uid(), 7000);
        String me = "m-" + BookingApiTest.uid();
        String second = home(next, consumer(me)).get("masters").get(1).get("id").asString();
        mvc.perform(org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put("/api/v1/me/catalog/masters/" + second + "/favorite")
                .with(consumer(me))).andExpect(status().isNoContent());
        JsonNode mine = home(next, consumer(me)).get("masters");
        assertThat(mine.get(0).get("id").asString()).isEqualTo(second);
        assertThat(mine.get(0).get("favorite").asBoolean()).isTrue();
        JsonNode marked = json(mvc.perform(get("/api/v1/me/favorite-masters").param("city", next).with(consumer(me)))
                .andExpect(status().isOk()));
        assertThat(marked).hasSize(1);
        assertThat(marked.get(0).get("id").asString()).isEqualTo(second);
        assertThat(marked.get(0).get("favorite").asBoolean()).isTrue();
        mvc.perform(get("/api/v1/me/favorite-masters").param("city", next)).andExpect(status().isUnauthorized());
        assertThat(home(next, null).get("masters").get(0).get("favorite").asBoolean()).isFalse();
        mvc.perform(delete("/api/v1/me/catalog/masters/" + second + "/favorite").with(consumer(me))).andExpect(status().isNoContent());
        assertThat(home(next, consumer(me)).get("masters").get(0).get("favorite").asBoolean()).isFalse();
    }

    @Test void bannersFollowTheLimitAndTheCity() throws Exception {
        String city = city();
        assertThat(home(city, null).get("banners")).isNotEmpty();
        send(put("/api/v1/control/home/sections").param("city", city), control(), layout(List.of(KEYS), "banners", 4)).andExpect(status().isOk());
        assertThat(home(city, null).get("banners")).isEmpty();
    }
}
