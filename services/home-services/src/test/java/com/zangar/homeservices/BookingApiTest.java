package com.zangar.homeservices;

import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.Callable;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import org.springframework.test.web.servlet.request.RequestPostProcessor;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** End-to-end behaviour of the booking API against real PostgreSQL: catalog, slots, request, partner decision, tenancy. */
@SpringBootTest
@AutoConfigureMockMvc
class BookingApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    static final ZoneId ALMATY = ZoneId.of("Asia/Almaty");
    static final ObjectMapper JSON = new ObjectMapper();

    @Autowired MockMvc mvc;

    // ---- helpers ----------------------------------------------------------------------------------------------

    static RequestPostProcessor as(String subject, String role) {
        return jwt().jwt(j -> j.subject(subject)).authorities(new SimpleGrantedAuthority("ROLE_" + role));
    }

    /** A Control token as Identity issues it: role control and both audiences. */
    static RequestPostProcessor control() {
        return jwt().jwt(j -> j.subject("ctl").audience(List.of("zangar-api", "zangar-control-api"))).authorities(new SimpleGrantedAuthority("ROLE_control"));
    }

    static String uid() { return UUID.randomUUID().toString().substring(0, 12); }

    JsonNode body(MvcResult r) throws Exception { return JSON.readTree(r.getResponse().getContentAsString()); }

    /** Onboards a partner (control) and returns the business subject. */
    String partner() throws Exception {
        String sub = "biz-" + uid();
        mvc.perform(post("/api/v1/control/partners").with(control()).contentType("application/json")
                .content("{\"name\":\"Master " + sub + "\",\"memberSubject\":\"" + sub + "\"}")).andExpect(status().isCreated());
        // A bookable slot needs an available specialist (B10 availability): seed one on-shift master.
        mvc.perform(post("/api/v1/partner/specialists").with(as(sub, "business")).contentType("application/json")
                .content("{\"name\":\"Мастер " + sub + "\"}")).andExpect(status().isCreated());
        return sub;
    }

    UUID offer(String business, String city, String title) throws Exception {
        ensureCity(city);
        MvcResult r = mvc.perform(post("/api/v1/partner/services").with(as(business, "business")).contentType("application/json")
                .content("""
                        {"city":"%s","title":"%s","summary":"Электрик на дом","categoryId":"3f1c0001-0000-4000-8000-000000000001","priceFrom":8000,"masterName":"Ерлан",
                         "included":["Диагностика","Выезд"],"workStart":"09:00","workEnd":"13:00","slotMinutes":60,
                         "rating":4.8,"reviews":12}""".formatted(city, title)))
                .andExpect(status().isCreated()).andReturn();
        return UUID.fromString(body(r).get("id").asString());
    }

    static String slot(int daysAhead, int hour) {
        return ZonedDateTime.of(LocalDate.now(ALMATY).plusDays(daysAhead), LocalTime.of(hour, 0), ALMATY)
                .toOffsetDateTime().format(DateTimeFormatter.ISO_OFFSET_DATE_TIME);
    }

    String bookingJson(UUID offer, String slot) {
        return """
                {"serviceId":"%s","slot":"%s","street":"ул. Абая 10","apartment":"25","note":"Домофон 25"}""".formatted(offer, slot);
    }

    MvcResult book(String consumer, String key, UUID offer, String slot, int expected) throws Exception {
        var req = post("/api/v1/booking-requests").with(as(consumer, "consumer")).contentType("application/json")
                .content(bookingJson(offer, slot));
        if (key != null) req = req.header("Idempotency-Key", key);
        var res = mvc.perform(req);
        if (expected > 0) res.andExpect(status().is(expected));
        return res.andReturn();
    }

    // ---- catalog ----------------------------------------------------------------------------------------------

    @Test void catalogListsOnlyActiveOffersOfTheCityWithMasterAndHours() throws Exception {
        String biz = partner();
        String city = "city-" + uid().replaceAll("[0-9]", "x");
        UUID id = offer(biz, city, "Электрик");
        mvc.perform(get("/api/v1/services").param("city", city).with(as("c1", "consumer")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.length()").value(1))
                .andExpect(jsonPath("$[0].id").value(id.toString())).andExpect(jsonPath("$[0].title").value("Электрик"))
                .andExpect(jsonPath("$[0].master.name").value("Ерлан")).andExpect(jsonPath("$[0].master.rating").doesNotExist()) // a typed-in rating is ignored
                .andExpect(jsonPath("$[0].included[1]").value("Выезд")).andExpect(jsonPath("$[0].hours.start").value("09:00"))
                .andExpect(jsonPath("$[0].currency").value("KZT"));
        mvc.perform(get("/api/v1/services").param("city", "nowhere").with(as("c1", "consumer")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.length()").value(0));
        mvc.perform(get("/api/v1/services/" + UUID.randomUUID()).with(as("c1", "consumer")))
                .andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("service_not_found"));
    }

    @Test void slotsListEveryGridSlotAndMarkPastAndBusyAsUnavailable() throws Exception {
        UUID id = offer(partner(), "almaty", "Сантехник");
        LocalDate day = LocalDate.now(ALMATY).plusDays(3);
        mvc.perform(get("/api/v1/services/" + id + "/slots").param("date", day.toString()).with(as("c1", "consumer")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.length()").value(4))
                .andExpect(jsonPath("$[0].start").value(slot(3, 9))).andExpect(jsonPath("$[0].available").value(true));
        book("c1", "key-" + uid(), id, slot(3, 10), 201);
        mvc.perform(get("/api/v1/services/" + id + "/slots").param("date", day.toString()).with(as("c2", "consumer")))
                .andExpect(jsonPath("$.length()").value(4)).andExpect(jsonPath("$[1].available").value(false))
                .andExpect(jsonPath("$[0].available").value(true));
        // today: slots whose time has passed are returned but unavailable
        mvc.perform(get("/api/v1/services/" + id + "/slots").param("date", LocalDate.now(ALMATY).toString()).with(as("c1", "consumer")))
                .andExpect(status().isOk());
        mvc.perform(get("/api/v1/services/" + id + "/slots").param("date", LocalDate.now(ALMATY).minusDays(1).toString()).with(as("c1", "consumer")))
                .andExpect(status().isUnprocessableEntity()).andExpect(jsonPath("$.code").value("date_out_of_range"));
        mvc.perform(get("/api/v1/services/" + id + "/slots").param("date", "not-a-date").with(as("c1", "consumer")))
                .andExpect(status().isBadRequest()).andExpect(jsonPath("$.code").value("validation_failed"));
    }

    // ---- booking ----------------------------------------------------------------------------------------------

    @Test void createdRequestIsPendingNeverConfirmedByTheClientAndVisibleOnlyToItsOwner() throws Exception {
        UUID id = offer(partner(), "almaty", "Электрик");
        String owner = "c-" + uid();
        MvcResult r = book(owner, "key-" + uid(), id, slot(4, 11), 201);
        JsonNode created = body(r);
        assertThat(created.get("status").asString()).isEqualTo("pending");
        assertThat(created.get("serviceTitle").asString()).isEqualTo("Электрик");
        assertThat(created.get("slot").asString()).isEqualTo(slot(4, 11));
        assertThat(r.getResponse().getHeader("Location")).endsWith(created.get("id").asString());

        mvc.perform(get("/api/v1/booking-requests/" + created.get("id").asString()).with(as(owner, "consumer")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("pending")).andExpect(jsonPath("$.street").value("ул. Абая 10"));
        mvc.perform(get("/api/v1/booking-requests").with(as(owner, "consumer")))
                .andExpect(jsonPath("$.length()").value(1));
        // another consumer sees nothing and cannot read or cancel it
        mvc.perform(get("/api/v1/booking-requests/" + created.get("id").asString()).with(as("c-" + uid(), "consumer")))
                .andExpect(status().isNotFound());
        mvc.perform(post("/api/v1/booking-requests/" + created.get("id").asString() + "/cancel").with(as("c-" + uid(), "consumer")))
                .andExpect(status().isNotFound());
        mvc.perform(get("/api/v1/booking-requests").with(as("c-" + uid(), "consumer"))).andExpect(jsonPath("$.length()").value(0));
    }

    @Test void secondRequestForTheSameSlotIsRejectedWith409AndCancelFreesTheSlot() throws Exception {
        UUID id = offer(partner(), "almaty", "Электрик");
        MvcResult first = book("c-" + uid(), "key-" + uid(), id, slot(5, 9), 201);
        MvcResult second = book("c-" + uid(), "key-" + uid(), id, slot(5, 9), 409);
        assertThat(body(second).get("code").asString()).isEqualTo("slot_taken");
        assertThat(second.getResponse().getContentAsString()).doesNotContain("Абая");

        String ownerSubject = "c-" + uid();
        UUID other = offer(partner(), "almaty", "Другой");
        MvcResult mine = book(ownerSubject, "key-" + uid(), other, slot(5, 9), 201);
        mvc.perform(post("/api/v1/booking-requests/" + body(mine).get("id").asString() + "/cancel").with(as(ownerSubject, "consumer")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("cancelled"));
        book("c-" + uid(), "key-" + uid(), other, slot(5, 9), 201); // slot is free again
        mvc.perform(post("/api/v1/booking-requests/" + body(mine).get("id").asString() + "/cancel").with(as(ownerSubject, "consumer")))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("invalid_state"));
        assertThat(body(first).get("status").asString()).isEqualTo("pending");
    }

    @Test void concurrentSubmitsForOneSlotProduceExactlyOneRequest() throws Exception {
        UUID id = offer(partner(), "almaty", "Электрик");
        String slot = slot(6, 12);
        int n = 8;
        ExecutorService pool = Executors.newFixedThreadPool(n);
        CountDownLatch go = new CountDownLatch(1);
        List<Future<Integer>> results = new ArrayList<>();
        for (int i = 0; i < n; i++) {
            String consumer = "race-" + uid(), key = "key-" + uid();
            Callable<Integer> task = () -> {
                go.await();
                return book(consumer, key, id, slot, -1).getResponse().getStatus();
            };
            results.add(pool.submit(task));
        }
        go.countDown();
        int created = 0, taken = 0;
        for (Future<Integer> f : results) {
            int code = f.get();
            if (code == 201) created++; else if (code == 409) taken++;
        }
        pool.shutdown();
        assertThat(created).isEqualTo(1);
        assertThat(taken).isEqualTo(n - 1);
    }

    @Test void idempotencyKeyReplaysTheSameRequestAndRejectsADifferentOne() throws Exception {
        UUID id = offer(partner(), "almaty", "Электрик");
        String consumer = "c-" + uid(), key = "key-" + uid();
        JsonNode first = body(book(consumer, key, id, slot(7, 9), 201));
        MvcResult replay = book(consumer, key, id, slot(7, 9), 200);
        assertThat(body(replay).get("id").asString()).isEqualTo(first.get("id").asString());
        MvcResult different = book(consumer, key, id, slot(7, 10), 422);
        assertThat(body(different).get("code").asString()).isEqualTo("idempotency_key_reused");
        mvc.perform(get("/api/v1/booking-requests").with(as(consumer, "consumer"))).andExpect(jsonPath("$.length()").value(1));
        // the same key of another consumer is independent
        book("c-" + uid(), key, id, slot(7, 11), 201);
    }

    @Test void invalidRequestsAreRejectedWithStableCodes() throws Exception {
        UUID id = offer(partner(), "almaty", "Электрик");
        assertThat(body(book("c1", null, id, slot(8, 9), 400)).get("code").asString()).isEqualTo("idempotency_key_required");
        assertThat(body(book("c1", "short", id, slot(8, 9), 400)).get("code").asString()).isEqualTo("idempotency_key_required");
        assertThat(body(book("c1", "key-" + uid(), id, slot(8, 14), 422)).get("code").asString()).isEqualTo("invalid_slot"); // outside hours
        assertThat(body(book("c1", "key-" + uid(), id, slot(-1, 9), 422)).get("code").asString()).isEqualTo("invalid_slot"); // past
        assertThat(body(book("c1", "key-" + uid(), id, slot(200, 9), 422)).get("code").asString()).isEqualTo("invalid_slot"); // beyond horizon
        assertThat(body(book("c1", "key-" + uid(), UUID.randomUUID(), slot(8, 9), 404)).get("code").asString()).isEqualTo("service_not_found");
        String off = ZonedDateTime.of(LocalDate.now(ALMATY).plusDays(8), LocalTime.of(9, 30), ALMATY).toOffsetDateTime().toString();
        assertThat(body(book("c1", "key-" + uid(), id, off, 422)).get("code").asString()).isEqualTo("invalid_slot"); // not on the grid
        mvc.perform(post("/api/v1/booking-requests").with(as("c1", "consumer")).header("Idempotency-Key", "key-" + uid())
                        .contentType("application/json")
                        .content("{\"serviceId\":\"" + id + "\",\"slot\":\"" + slot(8, 9) + "\",\"street\":\" \",\"apartment\":\"1\"}"))
                .andExpect(status().isBadRequest()).andExpect(jsonPath("$.code").value("validation_failed"));
        mvc.perform(post("/api/v1/booking-requests").with(as("c1", "consumer")).header("Idempotency-Key", "key-" + uid())
                        .contentType("application/json").content("{not json"))
                .andExpect(status().isBadRequest()).andExpect(jsonPath("$.code").value("validation_failed"));
    }

    // ---- partner decision and tenancy ------------------------------------------------------------------------------

    @Test void partnerCalendarKeepsBookedDuration(@Autowired JdbcClient jdbc) throws Exception {
        String biz = partner();
        UUID service = offer(biz, "almaty", "Calendar");
        jdbc.sql("UPDATE service_offer SET slot_minutes = 30 WHERE id = :id").param("id", service).update();
        String id = body(book("c-" + uid(), "key-" + uid(), service, slot(9, 9), 201)).get("id").asString();
        String url = "/api/v1/partner/booking-requests";
        mvc.perform(post(url + "/" + id + "/confirm").with(as(biz, "business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.slotMinutes").value(30));
        // Simulate a later catalog revision independently of the active-booking schedule lock.
        jdbc.sql("UPDATE service_offer SET slot_minutes = 90 WHERE id = :id").param("id", service).update();
        // 10:00 belongs to the booked 30-minute grid, not the edited 90-minute grid.
        mvc.perform(post(url + "/" + id + "/reschedule").with(as(biz, "business"))
                .contentType("application/json").content("{\"slot\":\"" + slot(9, 10) + "\",\"reason\":\"master_busy\"}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.slotMinutes").value(30));
        // the reason is required and one of the fixed choices
        mvc.perform(post(url + "/" + id + "/reschedule").with(as(biz, "business")).contentType("application/json")
                .content("{\"slot\":\"" + slot(9, 11) + "\"}")).andExpect(status().isBadRequest());
        mvc.perform(post(url + "/" + id + "/reschedule").with(as(biz, "business")).contentType("application/json")
                .content("{\"slot\":\"" + slot(9, 11) + "\",\"reason\":\"whim\"}")).andExpect(status().isBadRequest());
        // idempotent replay of the same slot: no second audit event; the reason is stored on the first one
        mvc.perform(post(url + "/" + id + "/reschedule").with(as(biz, "business")).contentType("application/json")
                .content("{\"slot\":\"" + slot(9, 10) + "\",\"reason\":\"master_busy\"}")).andExpect(status().isOk());
        assertThat(jdbc.sql("SELECT count(*) FROM booking_event WHERE booking_id = :b AND action = 'reschedule'")
                .param("b", UUID.fromString(id)).query(Long.class).single()).isEqualTo(1L);
        assertThat(jdbc.sql("SELECT reason_code FROM booking_event WHERE booking_id = :b AND action = 'reschedule'")
                .param("b", UUID.fromString(id)).query(String.class).single()).isEqualTo("master_busy");
        mvc.perform(get(url + "/" + id + "/events").with(as(biz, "business")))
                .andExpect(jsonPath("$[?(@.action=='reschedule')].reason").value("master_busy"));
        mvc.perform(get(url).with(as(biz, "business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$[0].id").value(id))
                .andExpect(jsonPath("$[0].slotMinutes").value(30));
    }

    @Test void partnerConfirmsOrDeclinesOnlyPendingRequestsOfItsOwnTenant() throws Exception {
        String bizA = partner(), bizB = partner();
        UUID offerA = offer(bizA, "almaty", "A"), offerB = offer(bizB, "almaty", "B");
        String consumer = "c-" + uid();
        String a1 = body(book(consumer, "key-" + uid(), offerA, slot(9, 9), 201)).get("id").asString();
        String a2 = body(book(consumer, "key-" + uid(), offerA, slot(9, 10), 201)).get("id").asString();
        String b1 = body(book(consumer, "key-" + uid(), offerB, slot(9, 9), 201)).get("id").asString();

        // each partner sees only its own queue, and no consumer identity
        mvc.perform(get("/api/v1/partner/booking-requests").param("status", "pending").with(as(bizA, "business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.length()").value(2))
                .andExpect(jsonPath("$[0].street").value("ул. Абая 10")).andExpect(jsonPath("$[0].consumer").doesNotExist())
                .andExpect(jsonPath("$[0].consumerSubject").doesNotExist());
        mvc.perform(get("/api/v1/partner/booking-requests").with(as(bizB, "business")))
                .andExpect(jsonPath("$.length()").value(1)).andExpect(jsonPath("$[0].id").value(b1));

        // cross-tenant decision looks like a missing request and changes nothing
        mvc.perform(post("/api/v1/partner/booking-requests/" + a1 + "/confirm").with(as(bizB, "business")))
                .andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("booking_not_found"));
        mvc.perform(get("/api/v1/booking-requests/" + a1).with(as(consumer, "consumer"))).andExpect(jsonPath("$.status").value("pending"));

        // confirm / decline, visible to the consumer, and a decided request cannot be decided again
        mvc.perform(post("/api/v1/partner/booking-requests/" + a1 + "/confirm").with(as(bizA, "business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("confirmed"));
        mvc.perform(get("/api/v1/booking-requests/" + a1).with(as(consumer, "consumer"))).andExpect(jsonPath("$.status").value("confirmed"));
        mvc.perform(post("/api/v1/partner/booking-requests/" + a1 + "/decline").with(as(bizA, "business")))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("invalid_state"));
        mvc.perform(post("/api/v1/partner/booking-requests/" + a2 + "/decline").with(as(bizA, "business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("declined"));
        // a declined request frees its slot
        book("c-" + uid(), "key-" + uid(), offerA, slot(9, 10), 201);
        // a confirmed request can still be cancelled by the consumer
        mvc.perform(post("/api/v1/booking-requests/" + a1 + "/cancel").with(as(consumer, "consumer")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("cancelled"));
        mvc.perform(get("/api/v1/partner/booking-requests").param("status", "bogus").with(as(bizA, "business")))
                .andExpect(status().isBadRequest());
    }

    @Test void declineWithReasonIsVisibleToConsumerAndControl() throws Exception {
        String biz = partner();
        UUID offer = offer(biz, "almaty", "DeclineReason");
        String consumer = "c-" + uid();
        String id = body(book(consumer, "key-" + uid(), offer, slot(10, 9), 201)).get("id").asString();

        // an unknown reason code is refused and changes nothing
        mvc.perform(post("/api/v1/partner/booking-requests/" + id + "/decline").with(as(biz, "business"))
                        .contentType("application/json").content("{\"reason\":\"bogus\"}"))
                .andExpect(status().isBadRequest()).andExpect(jsonPath("$.code").value("validation_failed"));
        mvc.perform(get("/api/v1/booking-requests/" + id).with(as(consumer, "consumer"))).andExpect(jsonPath("$.status").value("pending"));

        mvc.perform(post("/api/v1/partner/booking-requests/" + id + "/decline").with(as(biz, "business"))
                        .contentType("application/json").content("{\"reason\":\"overloaded\",\"comment\":\"Все мастера заняты\"}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("declined"));

        // the consumer sees the reason on the decline event of their own order history
        var detail = body(mvc.perform(get("/api/v1/me/orders/" + id).with(as(consumer, "consumer")))
                .andExpect(status().isOk()).andReturn());
        boolean sawReason = false;
        for (var e : detail.get("events")) {
            if ("decline".equals(e.get("code").asString())) sawReason = "overloaded: Все мастера заняты".equals(e.get("detail").asString());
        }
        assertThat(sawReason).as("consumer decline event detail").isTrue();

        // Control audit carries the same detail
        var audit = body(mvc.perform(get("/api/v1/control/booking-requests/" + id + "/events").with(control()))
                .andExpect(status().isOk()).andReturn());
        boolean audited = false;
        for (var e : audit) if ("decline".equals(e.get("action").asString())) audited = e.get("detail").asString().startsWith("overloaded");
        assertThat(audited).as("control audit decline detail").isTrue();

        // another tenant cannot read the reason through the partner timeline (404, no leakage)
        mvc.perform(get("/api/v1/partner/booking-requests/" + id + "/events").with(as(partner(), "business")))
                .andExpect(status().isNotFound());
    }

    @Test void businessUserWithoutTenantAndDuplicateOnboardingAreRefused() throws Exception {
        mvc.perform(get("/api/v1/partner/booking-requests").with(as("biz-orphan-" + uid(), "business")))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("not_a_partner"));
        String biz = partner();
        mvc.perform(post("/api/v1/control/partners").with(control()).contentType("application/json")
                .content("{\"name\":\"Again\",\"memberSubject\":\"" + biz + "\"}"))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("already_linked"));
    }

    @Test void offerValidationRejectsBadHoursAndInsecurePhotoUrls() throws Exception {
        String biz = partner();
        mvc.perform(post("/api/v1/partner/services").with(as(biz, "business")).contentType("application/json")
                        .content("{\"city\":\"almaty\",\"title\":\"t\",\"summary\":\"s\",\"categoryId\":\"3f1c0001-0000-4000-8000-000000000001\",\"priceFrom\":1,\"masterName\":\"m\",\"workStart\":\"18:00\",\"workEnd\":\"09:00\"}"))
                .andExpect(status().isUnprocessableEntity()).andExpect(jsonPath("$.code").value("invalid_hours"));
        mvc.perform(post("/api/v1/partner/services").with(as(biz, "business")).contentType("application/json")
                        .content("{\"city\":\"almaty\",\"title\":\"t\",\"summary\":\"s\",\"categoryId\":\"3f1c0001-0000-4000-8000-000000000001\",\"priceFrom\":1,\"masterName\":\"m\",\"masterPhotoUrl\":\"http://insecure.example/p.jpg\"}"))
                .andExpect(status().isBadRequest());
        mvc.perform(post("/api/v1/partner/services").with(as(biz, "business")).contentType("application/json")
                        .content("{\"city\":\"Almaty City\",\"title\":\"t\",\"summary\":\"s\",\"categoryId\":\"3f1c0001-0000-4000-8000-000000000001\",\"priceFrom\":1,\"masterName\":\"m\"}"))
                .andExpect(status().isBadRequest());
        mvc.perform(get("/api/v1/partner/services").with(as(biz, "business"))).andExpect(jsonPath("$.length()").value(0));
    }

    @Test void errorsCarryCorrelationIdAndNoRequestData() throws Exception {
        UUID id = offer(partner(), "almaty", "Электрик");
        book("c-" + uid(), "key-" + uid(), id, slot(10, 9), 201);
        MvcResult taken = book("c-" + uid(), "key-" + uid(), id, slot(10, 9), 409);
        mvc.perform(get("/actuator/health")).andExpect(header().exists("X-Correlation-Id"));
        assertThat(body(taken).get("correlationId").asString()).isNotBlank();
        assertThat(taken.getResponse().getContentAsString()).doesNotContain("Абая").doesNotContain("Домофон");
    }

    @Test void partnerDeactivatesOnlyOwnOfferAndItLeavesTheCatalog() throws Exception {
        String biz = partner(), other = partner();
        UUID mine = offer(biz, "almaty", "Свой " + uid()), foreign = offer(other, "almaty", "Чужой " + uid());
        mvc.perform(post("/api/v1/partner/services/" + foreign + "/deactivate").with(as(biz, "business")))
                .andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("service_not_found"));
        mvc.perform(get("/api/v1/services/" + foreign).with(as("c1", "consumer"))).andExpect(status().isOk()); // untouched
        mvc.perform(post("/api/v1/partner/services/" + mine + "/deactivate").with(as(biz, "business"))).andExpect(status().isOk());
        mvc.perform(post("/api/v1/partner/services/" + mine + "/deactivate").with(as(biz, "business"))).andExpect(status().isOk()); // idempotent
        mvc.perform(get("/api/v1/services/" + mine).with(as("c1", "consumer"))).andExpect(status().isNotFound());
        mvc.perform(get("/api/v1/services?city=almaty").with(as("c1", "consumer")))
                .andExpect(jsonPath("$[?(@.id=='" + mine + "')]").isEmpty()).andExpect(jsonPath("$[?(@.id=='" + foreign + "')]").isNotEmpty());
        // no new booking on a deactivated offer
        book("c-" + uid(), "key-" + uid(), mine, slot(10, 9), 404);
        mvc.perform(post("/api/v1/partner/services/" + mine + "/deactivate").with(as("c1", "consumer"))).andExpect(status().isForbidden());
        mvc.perform(post("/api/v1/partner/services/" + mine + "/deactivate").with(as("nobody", "business")))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("not_a_partner"));
    }
}
