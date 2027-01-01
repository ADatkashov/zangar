package com.zangar.homeservices;

import com.zangar.homeservices.geo.domain.GeoProvider;
import com.zangar.homeservices.geo.domain.RouteProvider;
import com.zangar.homeservices.media.domain.PhotoStorage;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Primary;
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

/** The order checkout against real PostgreSQL: details, problem photos, address point, drafts, idempotency and isolation. */
@SpringBootTest
@AutoConfigureMockMvc
class CheckoutApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); r.add("zangar.photos.provider", () -> "fake"); }

    static final Set<String> STORED = ConcurrentHashMap.newKeySet();
    static final Set<String> REMOVED = ConcurrentHashMap.newKeySet();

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
                @Override public void deleteImage(String key) { REMOVED.add(key); STORED.remove(key); }
                @Override public boolean exists(String key, long sizeBytes) { return STORED.contains(key); }
            };
        }

        @Bean @Primary GeoProvider fakeGeo() {
            return new GeoProvider() {
                @Override public List<Place> search(String query, Area area, String lang) {
                    return List.of(new Place("ул. Сатпаева 24, Алматы", "ул. Сатпаева, 24", 43.2389, 76.9286),
                            new Place("far away", "Far street 1", 51.1, 71.4));
                }
                @Override public Place reverse(double latitude, double longitude, String lang) {
                    return latitude > 43.3 ? null : new Place("ул. Абая 10, Алматы", "ул. Абая, 10", latitude, longitude);
                }
            };
        }

        @Bean @Primary RouteProvider fakeRouter() {
            return (fromLat, fromLon, toLat, toLon, profile) -> new RouteProvider.Route(3662.0, 318.0, profile);
        }
    }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    private JsonNode body(MvcResult r) throws Exception { return BookingApiTest.JSON.readTree(r.getResponse().getContentAsString()); }

    private String uid() { return BookingApiTest.uid(); }

    private UUID offer(String biz, String city) throws Exception {
        return UUID.fromString(body(mvc.perform(post("/api/v1/partner/services").with(BookingApiTest.as(biz, "business")).contentType("application/json")
                .content("""
                        {"city":"%s","title":"Установка смесителя","summary":"Замена","categoryId":"3f1c0001-0000-4000-8000-000000000001","priceFrom":6000,"masterName":"Алмат",
                         "workStart":"09:00","workEnd":"13:00","slotMinutes":60}""".formatted(city)))
                .andExpect(status().isCreated()).andReturn()).get("id").asString());
    }

    private String partner() throws Exception {
        String sub = "biz-" + uid();
        mvc.perform(post("/api/v1/control/partners").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"name\":\"M " + sub + "\",\"memberSubject\":\"" + sub + "\"}")).andExpect(status().isCreated());
        // Bookable slots need an available specialist (B10 availability).
        mvc.perform(post("/api/v1/partner/specialists").with(BookingApiTest.as(sub, "business")).contentType("application/json")
                .content("{\"name\":\"Мастер " + sub + "\"}")).andExpect(status().isCreated());
        return sub;
    }

    /** Reserves, "uploads" and confirms one photo; returns its id. */
    private UUID photo(String owner) throws Exception {
        MvcResult r = mvc.perform(post("/api/v1/me/order-photos").with(BookingApiTest.as(owner, "consumer")).contentType("application/json")
                .content("{\"contentType\":\"image/jpeg\",\"sizeBytes\":2048}")).andExpect(status().isCreated()).andReturn();
        UUID id = UUID.fromString(body(r).get("photo").get("id").asString());
        assertThat(body(r).get("uploadUrl").asString()).isEqualTo("https://storage.test/order-photos/" + id);
        STORED.add("order-photos/" + id);
        mvc.perform(post("/api/v1/me/order-photos/" + id + "/confirm").with(BookingApiTest.as(owner, "consumer")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("uploaded"));
        return id;
    }

    private String order(UUID offer, String slot, String extra) {
        return """
                {"serviceId":"%s","slot":"%s","street":"ул. Сатпаева, 24","apartment":"56","note":"Нужно установить смеситель"%s}""".formatted(offer, slot, extra);
    }

    private MvcResult create(String owner, String key, String json, int expected) throws Exception {
        return mvc.perform(post("/api/v1/booking-requests").with(BookingApiTest.as(owner, "consumer")).header("Idempotency-Key", key)
                .contentType("application/json").content(json)).andExpect(status().is(expected)).andReturn();
    }

    @Test void orderCarriesDetailsPriceSnapshotNumberAndPhotosAndIgnoresClientPrice() throws Exception {
        String biz = partner();
        UUID offer = offer(biz, "almaty");
        String owner = "c-" + uid();
        UUID p1 = photo(owner), p2 = photo(owner);
        String extra = ",\"urgent\":true,\"materialsNeeded\":true,\"latitude\":43.2389,\"longitude\":76.9286,\"entrance\":\"3\",\"floor\":\"5\","
                + "\"addressComment\":\"Домофон не работает\",\"priceFrom\":1,\"priceType\":\"fixed\",\"photoIds\":[\"" + p1 + "\",\"" + p2 + "\"]";
        JsonNode o = body(create(owner, "key-" + uid(), order(offer, BookingApiTest.slot(5, 10), extra), 201));
        assertThat(o.get("status").asString()).isEqualTo("pending");
        assertThat(o.get("orderNumber").asString()).matches("Z-\\d{6,}");
        assertThat(o.get("urgent").asBoolean()).isTrue();
        assertThat(o.get("materialsNeeded").asBoolean()).isTrue();
        assertThat(o.get("priceFrom").asInt()).isEqualTo(6000); // the server's snapshot, not the client's 1
        assertThat(o.get("priceType").asString()).isEqualTo("from");
        assertThat(o.get("currency").asString()).isEqualTo("KZT");
        assertThat(o.get("latitude").asDouble()).isEqualTo(43.2389);
        assertThat(o.get("entrance").asString()).isEqualTo("3");
        assertThat(o.get("floor").asString()).isEqualTo("5");
        assertThat(o.get("addressComment").asString()).isEqualTo("Домофон не работает");
        assertThat(o.get("photoCount").asInt()).isEqualTo(2);
        String id = o.get("id").asString();

        // the consumer and the partner see the photos; the partner sees the flags and the number; urgent orders lead the partner's list
        mvc.perform(get("/api/v1/booking-requests/" + id + "/problem-photos").with(BookingApiTest.as(owner, "consumer")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.length()").value(2));
        mvc.perform(get("/api/v1/booking-requests/" + id + "/problem-photos/" + p1 + "/view").with(BookingApiTest.as(owner, "consumer")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.url").value("https://storage.test/view/order-photos/" + p1));
        mvc.perform(get("/api/v1/partner/booking-requests/" + id + "/problem-photos").with(BookingApiTest.as(biz, "business")))
                .andExpect(jsonPath("$.length()").value(2));
        create(owner, "key-" + uid(), order(offer, BookingApiTest.slot(5, 9), ""), 201);
        mvc.perform(get("/api/v1/partner/booking-requests").with(BookingApiTest.as(biz, "business")))
                .andExpect(jsonPath("$[0].id").value(id)).andExpect(jsonPath("$[0].urgent").value(true))
                .andExpect(jsonPath("$[0].materialsNeeded").value(true)).andExpect(jsonPath("$[0].orderNumber").value(o.get("orderNumber").asString()))
                .andExpect(jsonPath("$[0].problemPhotoCount").value(2));
        // numbers are unique
        JsonNode second = body(mvc.perform(get("/api/v1/booking-requests").with(BookingApiTest.as(owner, "consumer"))).andReturn());
        assertThat(second.get(0).get("orderNumber").asString()).isNotEqualTo(second.get(1).get("orderNumber").asString());
    }

    @Test void problemPhotosAreIsolatedByOwnerOrderAndTenant() throws Exception {
        String biz = partner(), other = partner();
        UUID offer = offer(biz, "almaty");
        String owner = "c-" + uid(), stranger = "c-" + uid();
        UUID p = photo(owner);
        // another customer cannot read, confirm, delete or attach it
        mvc.perform(get("/api/v1/me/order-photos/" + p + "/view").with(BookingApiTest.as(stranger, "consumer"))).andExpect(status().isNotFound());
        mvc.perform(post("/api/v1/me/order-photos/" + p + "/confirm").with(BookingApiTest.as(stranger, "consumer"))).andExpect(status().isNotFound());
        mvc.perform(delete("/api/v1/me/order-photos/" + p).with(BookingApiTest.as(stranger, "consumer"))).andExpect(status().isNoContent());
        mvc.perform(get("/api/v1/me/order-photos/" + p + "/view").with(BookingApiTest.as(owner, "consumer"))).andExpect(status().isOk()); // still there
        create(stranger, "key-" + uid(), order(offer, BookingApiTest.slot(6, 9), ",\"photoIds\":[\"" + p + "\"]"), 422);
        // nothing was created by the refused request, and the slot is still free
        mvc.perform(get("/api/v1/booking-requests").with(BookingApiTest.as(stranger, "consumer"))).andExpect(jsonPath("$.length()").value(0));
        // a reserved-but-not-uploaded photo cannot be attached
        UUID reserved = UUID.fromString(body(mvc.perform(post("/api/v1/me/order-photos").with(BookingApiTest.as(owner, "consumer")).contentType("application/json")
                .content("{\"contentType\":\"image/png\",\"sizeBytes\":10}")).andExpect(status().isCreated()).andReturn()).get("photo").get("id").asString());
        mvc.perform(post("/api/v1/me/order-photos/" + reserved + "/confirm").with(BookingApiTest.as(owner, "consumer")))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("not_uploaded"));
        create(owner, "key-" + uid(), order(offer, BookingApiTest.slot(6, 9), ",\"photoIds\":[\"" + reserved + "\"]"), 422);
        // attached once: another order cannot reuse it, it cannot be deleted, and only participants of that order see it
        JsonNode o = body(create(owner, "key-" + uid(), order(offer, BookingApiTest.slot(6, 10), ",\"photoIds\":[\"" + p + "\"]"), 201));
        create(owner, "key-" + uid(), order(offer, BookingApiTest.slot(6, 11), ",\"photoIds\":[\"" + p + "\"]"), 422);
        mvc.perform(delete("/api/v1/me/order-photos/" + p).with(BookingApiTest.as(owner, "consumer"))).andExpect(status().isConflict());
        String id = o.get("id").asString();
        mvc.perform(get("/api/v1/booking-requests/" + id + "/problem-photos").with(BookingApiTest.as(stranger, "consumer"))).andExpect(status().isNotFound());
        mvc.perform(get("/api/v1/partner/booking-requests/" + id + "/problem-photos").with(BookingApiTest.as(other, "business"))).andExpect(status().isNotFound());
        mvc.perform(get("/api/v1/partner/booking-requests/" + id + "/problem-photos/" + p + "/view").with(BookingApiTest.as(other, "business")))
                .andExpect(status().isNotFound());
        // the master's evidence is a different resource and does not list the problem photo
        mvc.perform(get("/api/v1/booking-requests/" + id + "/photos").with(BookingApiTest.as(owner, "consumer")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.length()").value(0));
    }

    @Test void photoLimitDeletionAndAbandonedReservationsAreHandled() throws Exception {
        String owner = "c-" + uid();
        List<UUID> ids = new ArrayList<>();
        for (int i = 0; i < 5; i++) ids.add(photo(owner));
        mvc.perform(post("/api/v1/me/order-photos").with(BookingApiTest.as(owner, "consumer")).contentType("application/json")
                .content("{\"contentType\":\"image/jpeg\",\"sizeBytes\":10}")).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("photo_limit"));
        mvc.perform(post("/api/v1/me/order-photos").with(BookingApiTest.as(owner, "consumer")).contentType("application/json")
                .content("{\"contentType\":\"image/gif\",\"sizeBytes\":10}")).andExpect(status().isBadRequest());
        mvc.perform(post("/api/v1/me/order-photos").with(BookingApiTest.as(owner, "consumer")).contentType("application/json")
                .content("{\"contentType\":\"image/jpeg\",\"sizeBytes\":99999999}")).andExpect(status().isBadRequest());
        // deleting one frees a place and removes the object
        mvc.perform(delete("/api/v1/me/order-photos/" + ids.get(0)).with(BookingApiTest.as(owner, "consumer"))).andExpect(status().isNoContent());
        assertThat(REMOVED).contains("order-photos/" + ids.get(0));
        mvc.perform(delete("/api/v1/me/order-photos/" + ids.get(0)).with(BookingApiTest.as(owner, "consumer"))).andExpect(status().isNoContent()); // idempotent
        UUID again = photo(owner);
        // a reservation older than a day is cleaned on the next request
        jdbc.sql("UPDATE order_photo SET created_at = current_timestamp - interval '2 days' WHERE id = :id").param("id", ids.get(1)).update();
        photo(owner);
        assertThat(REMOVED).contains("order-photos/" + ids.get(1));
        mvc.perform(get("/api/v1/me/order-photos/" + ids.get(1) + "/view").with(BookingApiTest.as(owner, "consumer"))).andExpect(status().isNotFound());
        assertThat(again).isNotNull();
    }

    @Test void pointMustBeCompleteAndInsideTheCityOfTheService() throws Exception {
        UUID offer = offer(partner(), "almaty");
        String owner = "c-" + uid();
        create(owner, "key-" + uid(), order(offer, BookingApiTest.slot(7, 9), ",\"latitude\":51.1,\"longitude\":71.4"), 422);
        mvc.perform(post("/api/v1/booking-requests").with(BookingApiTest.as(owner, "consumer")).header("Idempotency-Key", "key-" + uid()).contentType("application/json")
                .content(order(offer, BookingApiTest.slot(7, 9), ",\"latitude\":51.1,\"longitude\":71.4"))).andExpect(jsonPath("$.code").value("address_outside_city"));
        create(owner, "key-" + uid(), order(offer, BookingApiTest.slot(7, 9), ",\"latitude\":43.2"), 422);
        create(owner, "key-" + uid(), order(offer, BookingApiTest.slot(7, 9), ",\"latitude\":143.2,\"longitude\":76.9"), 400);
        create(owner, "key-" + uid(), order(offer, BookingApiTest.slot(7, 9), ",\"photoIds\":[\"" + UUID.randomUUID() + "\"]"), 422);
        create(owner, "key-" + uid(), order(offer, BookingApiTest.slot(7, 9), ",\"note\":\"" + "x".repeat(501) + "\""), 400);
        create(owner, "key-" + uid(), order(offer, BookingApiTest.slot(7, 9), ""), 201); // no point at all is allowed (manual address)
    }

    @Test void retriesAreIdempotentAndConcurrentSubmitsCreateOneOrder() throws Exception {
        UUID offer = offer(partner(), "almaty");
        String owner = "c-" + uid(), key = "key-" + uid();
        String json = order(offer, BookingApiTest.slot(8, 10), ",\"urgent\":true");
        JsonNode first = body(create(owner, key, json, 201));
        JsonNode replay = body(create(owner, key, json, 200));
        assertThat(replay.get("id").asString()).isEqualTo(first.get("id").asString());
        assertThat(replay.get("orderNumber").asString()).isEqualTo(first.get("orderNumber").asString());
        create(owner, key, json.replace("\"urgent\":true", "\"urgent\":false"), 422); // same key, different order

        String key2 = "key-" + uid();
        String json2 = order(offer, BookingApiTest.slot(8, 11), "");
        ExecutorService pool = Executors.newFixedThreadPool(6);
        CountDownLatch go = new CountDownLatch(1);
        List<Future<Integer>> results = new ArrayList<>();
        for (int i = 0; i < 6; i++) {
            results.add(pool.submit(() -> {
                go.await();
                return mvc.perform(post("/api/v1/booking-requests").with(BookingApiTest.as(owner, "consumer")).header("Idempotency-Key", key2)
                        .contentType("application/json").content(json2)).andReturn().getResponse().getStatus();
            }));
        }
        go.countDown();
        int created = 0;
        for (Future<Integer> f : results) { int s = f.get(); assertThat(s).isIn(200, 201); if (s == 201) created++; }
        pool.shutdown();
        assertThat(created).isEqualTo(1);
        mvc.perform(get("/api/v1/booking-requests").with(BookingApiTest.as(owner, "consumer"))).andExpect(jsonPath("$.length()").value(2));
    }

    @Test void draftSurvivesRestartIsPrivateAndClearedByTheOrder() throws Exception {
        UUID offer = offer(partner(), "almaty");
        String owner = "c-" + uid(), stranger = "c-" + uid();
        String url = "/api/v1/me/order-drafts/" + offer;
        mvc.perform(get(url).with(BookingApiTest.as(owner, "consumer"))).andExpect(status().isNoContent());
        mvc.perform(put(url).with(BookingApiTest.as(owner, "consumer")).contentType("application/json")
                .content("{\"description\":\"Течёт кран\",\"urgent\":true,\"step\":2}")).andExpect(status().isNoContent());
        mvc.perform(put(url).with(BookingApiTest.as(owner, "consumer")).contentType("application/json")
                .content("{\"description\":\"Течёт кран\",\"urgent\":false,\"step\":3}")).andExpect(status().isNoContent());
        mvc.perform(get(url).with(BookingApiTest.as(owner, "consumer"))).andExpect(status().isOk())
                .andExpect(jsonPath("$.step").value(3)).andExpect(jsonPath("$.urgent").value(false));
        mvc.perform(get(url).with(BookingApiTest.as(stranger, "consumer"))).andExpect(status().isNoContent());
        mvc.perform(put(url).with(BookingApiTest.as(owner, "consumer")).contentType("application/json").content("[1]")).andExpect(status().isBadRequest());
        mvc.perform(put("/api/v1/me/order-drafts/" + UUID.randomUUID()).with(BookingApiTest.as(owner, "consumer")).contentType("application/json")
                .content("{}")).andExpect(status().isNotFound());
        mvc.perform(put(url).with(BookingApiTest.as(owner, "consumer")).contentType("application/json")
                .content("{\"x\":\"" + "y".repeat(13_000) + "\"}")).andExpect(status().isPayloadTooLarge());
        create(owner, "key-" + uid(), order(offer, BookingApiTest.slot(9, 10), ""), 201);
        mvc.perform(get(url).with(BookingApiTest.as(owner, "consumer"))).andExpect(status().isNoContent()); // the order consumed the draft
        mvc.perform(delete(url).with(BookingApiTest.as(owner, "consumer"))).andExpect(status().isNoContent());
    }

    @Test void geocodingIsLimitedToTheCityAndReportsMissingAddresses() throws Exception {
        String c = "c-" + uid();
        mvc.perform(get("/api/v1/me/geo/city").with(BookingApiTest.as(c, "consumer"))).andExpect(status().isOk())
                .andExpect(jsonPath("$.centerLatitude").value(43.2389));
        mvc.perform(get("/api/v1/me/geo/search").param("q", "Сатпаева 24").with(BookingApiTest.as(c, "consumer")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.length()").value(1)).andExpect(jsonPath("$[0].street").value("ул. Сатпаева, 24"));
        mvc.perform(get("/api/v1/me/geo/search").param("q", "ab").with(BookingApiTest.as(c, "consumer"))).andExpect(status().isBadRequest());
        mvc.perform(get("/api/v1/me/geo/search").param("q", "Сатпаева").param("city", "nowhere").with(BookingApiTest.as(c, "consumer")))
                .andExpect(status().isNotFound());
        mvc.perform(get("/api/v1/me/geo/reverse").param("lat", "43.25").param("lon", "76.9").with(BookingApiTest.as(c, "consumer")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.street").value("ул. Абая, 10"));
        mvc.perform(get("/api/v1/me/geo/reverse").param("lat", "43.40").param("lon", "76.9").with(BookingApiTest.as(c, "consumer")))
                .andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("address_not_found"));
        mvc.perform(get("/api/v1/me/geo/reverse").param("lat", "51.1").param("lon", "71.4").with(BookingApiTest.as(c, "consumer")))
                .andExpect(status().isUnprocessableEntity()).andExpect(jsonPath("$.code").value("address_outside_city"));
        mvc.perform(get("/api/v1/me/geo/search").param("q", "Сатпаева").with(BookingApiTest.as(c, "business"))).andExpect(status().isOk()); // geo reads are public in Guest Mode
    }

    @Test void routingIsLimitedToTheCityAndOpenToConsumerAndSpecialist() throws Exception {
        String route = "/api/v1/me/geo/route?fromLat=43.2389&fromLon=76.8897&toLat=43.2366&toLon=76.9251";
        mvc.perform(get(route).with(BookingApiTest.as("c-" + uid(), "consumer")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.distanceMeters").value(3662.0))
                .andExpect(jsonPath("$.durationSeconds").value(318.0))
                .andExpect(jsonPath("$.profile").value("driving"));
        mvc.perform(get(route).with(BookingApiTest.as("p-" + uid(), "pro"))).andExpect(status().isOk());
        mvc.perform(get(route + "&profile=teleport").with(BookingApiTest.as("c-" + uid(), "consumer")))
                .andExpect(status().isBadRequest());
        mvc.perform(get("/api/v1/me/geo/route?fromLat=51.1&fromLon=71.4&toLat=43.2366&toLon=76.9251")
                .with(BookingApiTest.as("c-" + uid(), "consumer")))
                .andExpect(status().isUnprocessableEntity()).andExpect(jsonPath("$.code").value("address_outside_city"));
        mvc.perform(get(route).with(BookingApiTest.as("b-" + uid(), "business"))).andExpect(status().isForbidden());
    }

    @Test void savedAddressKeepsThePointAndIsNotDuplicatedByARetry() throws Exception {
        String c = "c-" + uid();
        UUID id = UUID.randomUUID();
        String json = "{\"label\":\"Дом\",\"street\":\"ул. Сатпаева, 24\",\"apartment\":\"56\",\"latitude\":43.2389,\"longitude\":76.9286,"
                + "\"entrance\":\"3\",\"floor\":\"5\",\"comment\":\"Домофон не работает\"}";
        mvc.perform(put("/api/v1/me/addresses/" + id).with(BookingApiTest.as(c, "consumer")).contentType("application/json").content(json)).andExpect(status().isCreated());
        mvc.perform(put("/api/v1/me/addresses/" + id).with(BookingApiTest.as(c, "consumer")).contentType("application/json").content(json)).andExpect(status().isOk());
        mvc.perform(get("/api/v1/me/addresses").with(BookingApiTest.as(c, "consumer"))).andExpect(jsonPath("$.length()").value(1))
                .andExpect(jsonPath("$[0].latitude").value(43.2389)).andExpect(jsonPath("$[0].entrance").value("3"))
                .andExpect(jsonPath("$[0].comment").value("Домофон не работает"));
        mvc.perform(put("/api/v1/me/addresses/" + UUID.randomUUID()).with(BookingApiTest.as(c, "consumer")).contentType("application/json")
                .content("{\"street\":\"ул. Абая\",\"latitude\":43.2}")).andExpect(status().isBadRequest());
        mvc.perform(put("/api/v1/me/addresses/" + UUID.randomUUID()).with(BookingApiTest.as(c, "consumer")).contentType("application/json")
                .content("{\"street\":\"ул. Абая\"}")).andExpect(status().isCreated()); // the old shape still works
    }
}
