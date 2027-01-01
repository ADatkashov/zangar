package com.zangar.homeservices;

import com.zangar.homeservices.specialists.application.SpecialistDirectory;
import java.util.UUID;
import java.util.concurrent.Executors;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.TimeoutException;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.hamcrest.Matchers.hasItem;
import static org.hamcrest.Matchers.not;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** A specialist is in one place at a time, and only what is really available and really rated is offered. */
@SpringBootTest
@AutoConfigureMockMvc
class OrderIntegrityApiTest extends IntegrationBase {
    private static final String CITY = "integrity-city";

    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;
    @Autowired SpecialistDirectory directory;
    @Autowired PlatformTransactionManager transactions;
    static final ObjectMapper JSON = new ObjectMapper();

    record Company(String business, UUID partner, UUID specialist) {}

    @Test void overlappingJobsAreNeverGivenToOneSpecialist() throws Exception {
        Company c = company();
        UUID twoHours = offer(c, 120), oneHour = offer(c, 60); // 09:00-11:00 and 10:00-11:00 overlap
        UUID first = order(twoHours, BookingApiTest.slot(20, 9), "c-" + BookingApiTest.uid());
        UUID second = order(oneHour, BookingApiTest.slot(20, 10), "c-" + BookingApiTest.uid());
        confirm(c, first);
        confirm(c, second);
        assign(c, first).andExpect(status().isOk());
        assign(c, first).andExpect(status().isOk()); // the order's own job never counts against it
        assign(c, second).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("specialist_busy"));
    }

    @Test void anAssignmentRacingADeactivationGivesTheOrderToNobody() throws Exception {
        Company c = company();
        UUID id = order(offer(c, 60), BookingApiTest.slot(28, 9), "c-" + BookingApiTest.uid());
        confirm(c, id);
        var pool = Executors.newSingleThreadExecutor();
        try {
            var tx = new TransactionTemplate(transactions);
            var waiting = tx.execute(t -> {
                directory.lock(c.specialist()); // stands for a deactivation that has not committed yet
                var assignment = pool.submit(() -> assign(c, id).andReturn().getResponse().getStatus());
                assertThatThrownBy(() -> assignment.get(2, TimeUnit.SECONDS)).isInstanceOf(TimeoutException.class);
                jdbc.sql("UPDATE specialist SET active = false WHERE id = :id").param("id", c.specialist()).update();
                return assignment;
            });
            assertThat(waiting.get(10, TimeUnit.SECONDS)).isEqualTo(404);
        } finally {
            pool.shutdownNow();
        }
        assertThat(jdbc.sql("SELECT count(*) FROM booking_request WHERE id = :id AND specialist_id IS NULL")
                .param("id", id).query(Long.class).single()).isEqualTo(1);
    }

    @Test void aMovedOrderKeepsItsSpecialistOnlyWhenTheyAreFree() throws Exception {
        Company c = company();
        addSpecialist(c.partner()); // somebody else is free, which used to be enough
        UUID twoHours = offer(c, 120), oneHour = offer(c, 60);
        String consumer = "c-" + BookingApiTest.uid();
        UUID busy = order(twoHours, BookingApiTest.slot(21, 9), "c-" + BookingApiTest.uid());
        UUID moving = order(oneHour, BookingApiTest.slot(22, 10), consumer);
        for (UUID id : new UUID[] {busy, moving}) {
            confirm(c, id);
            assign(c, id).andExpect(status().isOk());
        }
        reschedule(moving, consumer, BookingApiTest.slot(21, 10))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("slot_taken"));
        mvc.perform(post("/api/v1/partner/booking-requests/" + moving + "/reschedule").with(BookingApiTest.as(c.business(), "business"))
                        .contentType("application/json").content("{\"slot\":\"" + BookingApiTest.slot(21, 10) + "\",\"reason\":\"client_request\"}"))
                .andExpect(status().isConflict());
        reschedule(moving, consumer, BookingApiTest.slot(21, 11)).andExpect(status().isOk()).andExpect(jsonPath("$.status").value("assigned"));
        // the same request again changes nothing and records nothing
        reschedule(moving, consumer, BookingApiTest.slot(21, 11)).andExpect(status().isOk());
        assertThat(jdbc.sql("SELECT count(*) FROM booking_event WHERE booking_id = :id AND action = 'reschedule'")
                .param("id", moving).query(Long.class).single()).isEqualTo(1);
    }

    @Test void theCreateRequestCanBeRepeatedAfterTheOrderWasMoved() throws Exception {
        Company c = company();
        UUID offer = offer(c, 60);
        String consumer = "c-" + BookingApiTest.uid(), key = "k-" + BookingApiTest.uid();
        UUID id = order(offer, BookingApiTest.slot(23, 9), consumer, key);
        reschedule(id, consumer, BookingApiTest.slot(23, 11)).andExpect(status().isOk());
        create(offer, BookingApiTest.slot(23, 9), consumer, key).andExpect(status().isOk()).andExpect(jsonPath("$.id").value(id.toString()));
    }

    @Test void aRestrictedSpecialistDoesNotCountAsStaff() throws Exception {
        Company c = company();
        UUID offer = offer(c, 60);
        UUID id = order(offer, BookingApiTest.slot(24, 9), "c-" + BookingApiTest.uid());
        confirm(c, id);
        jdbc.sql("UPDATE specialist SET restricted = true WHERE id = :id").param("id", c.specialist()).update();
        assign(c, id).andExpect(status().isNotFound());
        create(offer, BookingApiTest.slot(24, 11), "c-" + BookingApiTest.uid(), "k-" + BookingApiTest.uid())
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("no_specialist_available"));
    }

    @Test void aMovedPendingOrderKeepsItsDecisionWindowAndNeverOutlivesTheVisit() throws Exception {
        Company c = company();
        String consumer = "c-" + BookingApiTest.uid();
        UUID id = order(offer(c, 60), BookingApiTest.slot(29, 9), consumer);
        // as if the visit had been close enough to cap the deadline below the normal window
        jdbc.sql("UPDATE booking_request SET decision_deadline_at = created_at + interval '1 minute' WHERE id = :id").param("id", id).update();
        reschedule(id, consumer, BookingApiTest.slot(29, 11)).andExpect(status().isOk());
        assertThat(jdbc.sql("""
                SELECT decision_deadline_at = LEAST(slot_start, created_at + make_interval(mins =>
                    (SELECT decision_window_minutes FROM control_order_policy WHERE id = 1)))
                FROM booking_request WHERE id = :id""").param("id", id).query(Boolean.class).single()).isTrue();
    }

    @Test void theAutomaticDeclineSurvivesTheRefusedLateDecision() throws Exception {
        Company c = company();
        UUID id = order(offer(c, 60), BookingApiTest.slot(25, 9), "c-" + BookingApiTest.uid());
        jdbc.sql("UPDATE booking_request SET decision_deadline_at = now() - interval '1 minute' WHERE id = :id").param("id", id).update();
        mvc.perform(post("/api/v1/partner/booking-requests/" + id + "/confirm").with(BookingApiTest.as(c.business(), "business")))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("decision_deadline_expired"));
        assertThat(jdbc.sql("SELECT status FROM booking_request WHERE id = :id").param("id", id).query(String.class).single()).isEqualTo("declined");
    }

    @Test void switchedOffCategoryAndRejectedServiceAreNeitherListedNorOrderable() throws Exception {
        Company c = company();
        UUID category = UUID.randomUUID();
        jdbc.sql("INSERT INTO service_category(id, title_ru, title_kk, title_en, sort_order, active) VALUES (:id, 'а', 'а', 'a', 900, true)")
                .param("id", category).update();
        UUID offer = offer(c, 60);
        jdbc.sql("UPDATE service_offer SET category_id = :cat WHERE id = :id").param("cat", category).param("id", offer).update();
        jdbc.sql("UPDATE service_category SET active = false WHERE id = :id").param("id", category).update();
        mvc.perform(get("/api/v1/me/catalog/services/" + offer).with(BookingApiTest.as("c-catalog", "consumer"))).andExpect(status().isNotFound());
        mvc.perform(get("/api/v1/services").param("city", CITY)).andExpect(jsonPath("$[*].id").value(not(hasItem(offer.toString()))));
        create(offer, BookingApiTest.slot(26, 9), "c-" + BookingApiTest.uid(), "k-" + BookingApiTest.uid()).andExpect(status().isNotFound());
        jdbc.sql("UPDATE service_category SET active = true WHERE id = :id").param("id", category).update();
        mvc.perform(get("/api/v1/services").param("city", CITY)).andExpect(jsonPath("$[*].id").value(hasItem(offer.toString())));
        jdbc.sql("UPDATE service_offer SET moderation_state = 'rejected' WHERE id = :id").param("id", offer).update();
        mvc.perform(get("/api/v1/me/catalog/services").with(BookingApiTest.as("c-catalog", "consumer")).param("city", CITY))
                .andExpect(status().isOk()).andExpect(jsonPath("$.items[*].id").value(not(hasItem(offer.toString()))));
        mvc.perform(get("/api/v1/me/catalog/services/" + offer).with(BookingApiTest.as("c-catalog", "consumer")))
                .andExpect(status().isNotFound());
    }

    @Test void aPartnerCannotTypeInItsOwnRating() throws Exception {
        Company c = company();
        JsonNode created = json(mvc.perform(post("/api/v1/partner/services").with(BookingApiTest.as(c.business(), "business"))
                .contentType("application/json").content(offerBody(60, ",\"rating\":5,\"reviews\":10000"))).andExpect(status().isCreated()));
        mvc.perform(get("/api/v1/services/" + created.get("id").asString())).andExpect(status().isOk())
                .andExpect(jsonPath("$.master.reviews").value(0)).andExpect(jsonPath("$.master.rating").doesNotExist());
    }

    @Test void whenOpenOrdersExceedTheListTheSoonestOnesStay() throws Exception {
        Company c = company();
        UUID id = order(offer(c, 60), BookingApiTest.slot(27, 9), "c-" + BookingApiTest.uid());
        jdbc.sql("""
                INSERT INTO booking_request
                SELECT (jsonb_populate_record(b, jsonb_build_object('id', gen_random_uuid(),
                          'slot_start', b.slot_start + (g || ' days')::interval, 'order_number', 'F-' || left(b.id::text, 8) || g,
                          'idempotency_key', b.idempotency_key || '+' || g))).*
                FROM booking_request b, generate_series(1, 200) g WHERE b.id = :id""").param("id", id).update();
        mvc.perform(get("/api/v1/partner/booking-requests").with(BookingApiTest.as(c.business(), "business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.length()").value(200))
                .andExpect(jsonPath("$[*].id").value(hasItem(id.toString())));
    }

    @Test void aNewOrderStaysInTheCompanyListBehindALongHistory() throws Exception {
        Company c = company();
        UUID id = order(offer(c, 60), BookingApiTest.slot(27, 9), "c-" + BookingApiTest.uid());
        jdbc.sql("""
                INSERT INTO booking_request
                SELECT (jsonb_populate_record(b, jsonb_build_object('id', gen_random_uuid(), 'status', 'completed',
                          'slot_start', b.slot_start - (g || ' days')::interval, 'order_number', 'H-' || left(b.id::text, 8) || g,
                          'idempotency_key', b.idempotency_key || '-' || g))).*
                FROM booking_request b, generate_series(1, 200) g WHERE b.id = :id""").param("id", id).update();
        mvc.perform(get("/api/v1/partner/booking-requests").with(BookingApiTest.as(c.business(), "business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.length()").value(200))
                .andExpect(jsonPath("$[*].id").value(hasItem(id.toString())));
    }

    private Company company() throws Exception {
        ensureCity(CITY);
        String business = "biz-" + BookingApiTest.uid();
        UUID partner = id(mvc.perform(post("/api/v1/control/partners").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"name\":\"I " + business + "\",\"memberSubject\":\"" + business + "\"}")).andExpect(status().isCreated()));
        return new Company(business, partner, addSpecialist(partner));
    }

    private UUID addSpecialist(UUID partner) throws Exception {
        return id(mvc.perform(post("/api/v1/control/partners/" + partner + "/specialists").with(BookingApiTest.control())
                .contentType("application/json").content("{\"name\":\"Мастер\",\"memberSubject\":\"pro-" + BookingApiTest.uid() + "\"}"))
                .andExpect(status().isCreated()));
    }

    private static String offerBody(int minutes, String extra) {
        return "{\"city\":\"" + CITY + "\",\"title\":\"Услуга\",\"summary\":\"Услуга на дом\",\"categoryId\":\"3f1c0001-0000-4000-8000-000000000001\",\"priceFrom\":8000,\"masterName\":\"Ерлан\","
                + "\"included\":[\"Диагностика\"],\"workStart\":\"09:00\",\"workEnd\":\"13:00\",\"slotMinutes\":" + minutes + extra + "}";
    }

    private UUID offer(Company c, int minutes) throws Exception {
        return id(mvc.perform(post("/api/v1/partner/services").with(BookingApiTest.as(c.business(), "business"))
                .contentType("application/json").content(offerBody(minutes, ""))).andExpect(status().isCreated()));
    }

    private ResultActions create(UUID offer, String slot, String consumer, String key) throws Exception {
        return mvc.perform(post("/api/v1/booking-requests").with(BookingApiTest.as(consumer, "consumer")).header("Idempotency-Key", key)
                .contentType("application/json").content("{\"serviceId\":\"" + offer + "\",\"slot\":\"" + slot
                        + "\",\"street\":\"ул. Абая 10\",\"apartment\":\"25\",\"note\":\"x\"}"));
    }

    private UUID order(UUID offer, String slot, String consumer) throws Exception {
        return order(offer, slot, consumer, "k-" + BookingApiTest.uid());
    }

    private UUID order(UUID offer, String slot, String consumer, String key) throws Exception {
        return id(create(offer, slot, consumer, key).andExpect(status().isCreated()));
    }

    private void confirm(Company c, UUID id) throws Exception {
        mvc.perform(post("/api/v1/partner/booking-requests/" + id + "/confirm").with(BookingApiTest.as(c.business(), "business")))
                .andExpect(status().isOk());
    }

    private ResultActions assign(Company c, UUID id) throws Exception {
        return mvc.perform(post("/api/v1/partner/booking-requests/" + id + "/assign").with(BookingApiTest.as(c.business(), "business"))
                .contentType("application/json").content("{\"specialistId\":\"" + c.specialist() + "\"}"));
    }

    private ResultActions reschedule(UUID id, String consumer, String slot) throws Exception {
        return mvc.perform(post("/api/v1/booking-requests/" + id + "/reschedule").with(BookingApiTest.as(consumer, "consumer"))
                .contentType("application/json").content("{\"slot\":\"" + slot + "\"}"));
    }

    private static JsonNode json(ResultActions r) throws Exception {
        return JSON.readTree(r.andReturn().getResponse().getContentAsString());
    }

    private static UUID id(ResultActions r) throws Exception {
        return UUID.fromString(json(r).get("id").asString());
    }
}
