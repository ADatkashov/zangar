package com.zangar.homeservices;

import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** Partner contract additions: price snapshot, cancelledBy, partner timeline and the partner disputes list. */
@SpringBootTest
@AutoConfigureMockMvc
class PartnerContractsApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @org.junit.jupiter.api.BeforeEach
    void directoryCity() {
        ensureCity("jobflow-city");
    }

    @Autowired MockMvc mvc;
    @Autowired org.springframework.jdbc.core.simple.JdbcClient jdbc;

    private String partnerListPath() { return "/api/v1/partner/booking-requests"; }

    @Test void partnerViewCarriesTheServerPriceSnapshot() throws Exception {
        JobFlow f = new JobFlow(mvc);
        JobFlow.Job j = f.jobAtArrived(51);
        mvc.perform(get(partnerListPath()).with(BookingApiTest.as(j.business(), "business")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[?(@.id=='" + j.id() + "')].priceFrom").value(org.hamcrest.Matchers.hasItem(8000)))
                .andExpect(jsonPath("$[?(@.id=='" + j.id() + "')].currency").value(org.hamcrest.Matchers.hasItem("KZT")))
                .andExpect(jsonPath("$[?(@.id=='" + j.id() + "')].cancelledBy").value(org.hamcrest.Matchers.hasItem(org.hamcrest.Matchers.nullValue())));
    }

    @Test void partnerTimelineIsTenantScopedAndHidesSubjectsAndDetails() throws Exception {
        JobFlow f = new JobFlow(mvc);
        JobFlow.Job j = f.jobAtArrived(52);
        String events = "/api/v1/partner/booking-requests/" + j.id() + "/events";
        String body = mvc.perform(get(events).with(BookingApiTest.as(j.business(), "business")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[?(@.action=='confirm')].actorRole").value(org.hamcrest.Matchers.hasItem("business")))
                .andExpect(jsonPath("$[?(@.action=='accept')].actorRole").value(org.hamcrest.Matchers.hasItem("pro")))
                .andExpect(jsonPath("$[0].actorSubject").doesNotExist())
                .andExpect(jsonPath("$[0].detail").doesNotExist())
                .andReturn().getResponse().getContentAsString();
        org.assertj.core.api.Assertions.assertThat(body).doesNotContain(j.client());
        // another tenant and a missing booking are indistinguishable; the wrong platform role is 403
        JobFlow.Job other = f.jobAtArrived(53);
        mvc.perform(get(events).with(BookingApiTest.as(other.business(), "business"))).andExpect(status().isNotFound());
        mvc.perform(get("/api/v1/partner/booking-requests/" + UUID.randomUUID() + "/events")
                .with(BookingApiTest.as(j.business(), "business"))).andExpect(status().isNotFound());
        mvc.perform(get(events).with(BookingApiTest.as(j.client(), "consumer"))).andExpect(status().isForbidden());
        mvc.perform(get(events).with(BookingApiTest.as("biz-nolink-" + BookingApiTest.uid(), "business")))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("not_a_partner"));
    }

    @Test void cancelledByNamesTheCancellingRoleWithoutTheConsumerReason() throws Exception {
        JobFlow f = new JobFlow(mvc);
        // business cancels an arrived job: cancelledBy=business, and no reason text anywhere in the partner view
        JobFlow.Job j = f.jobAtArrived(54);
        mvc.perform(post("/api/v1/partner/booking-requests/" + j.id() + "/cancel").with(BookingApiTest.as(j.business(), "business")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.cancelledBy").value("business"))
                .andExpect(jsonPath("$.status").value("cancelled"));
        String body = mvc.perform(get(partnerListPath() + "?status=cancelled").with(BookingApiTest.as(j.business(), "business")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[?(@.id=='" + j.id() + "')].cancelledBy").value(org.hamcrest.Matchers.hasItem("business")))
                .andReturn().getResponse().getContentAsString();
        // the free-text field is absent (the structured category field is the B5 contract, checked below)
        org.assertj.core.api.Assertions.assertThat(body).doesNotContain("\"cancelReason\":");
        // a pending booking the consumer cancels (with a reason) reports cancelledBy=consumer, still without the reason
        String uid = BookingApiTest.uid();
        String biz = "biz-" + uid, client = "c-" + uid;
        UUID partner = java.util.UUID.fromString(BookingApiTest.JSON.readTree(mvc.perform(post("/api/v1/control/partners")
                        .with(BookingApiTest.control()).contentType("application/json")
                        .content("{\"name\":\"F " + biz + "\",\"memberSubject\":\"" + biz + "\"}"))
                        .andExpect(status().isCreated()).andReturn().getResponse().getContentAsString()).get("id").asString());
        UUID offer = java.util.UUID.fromString(BookingApiTest.JSON.readTree(mvc.perform(post("/api/v1/partner/services")
                        .with(BookingApiTest.as(biz, "business")).contentType("application/json")
                        .content("{\"city\":\"jobflow-city\",\"title\":\"Электрик\",\"summary\":\"Электрик на дом\",\"categoryId\":\"3f1c0001-0000-4000-8000-000000000001\",\"priceFrom\":8000,"
                                + "\"masterName\":\"Ерлан\",\"included\":[\"Диагностика\"],\"workStart\":\"09:00\",\"workEnd\":\"13:00\",\"slotMinutes\":60}"))
                        .andExpect(status().isCreated()).andReturn().getResponse().getContentAsString()).get("id").asString());
        mvc.perform(post("/api/v1/partner/specialists").with(BookingApiTest.as(biz, "business")).contentType("application/json")
                        .content("{\"name\":\"Мастер " + biz + "\"}"))
                .andExpect(status().isCreated());
        UUID pendingId = java.util.UUID.fromString(BookingApiTest.JSON.readTree(mvc.perform(post("/api/v1/booking-requests")
                        .with(BookingApiTest.as(client, "consumer")).header("Idempotency-Key", "k-" + uid).contentType("application/json")
                        .content("{\"serviceId\":\"" + offer + "\",\"slot\":\"" + BookingApiTest.slot(55, 10) + "\",\"street\":\"ул. Абая 10\",\"apartment\":\"25\",\"note\":\"x\",\"latitude\":43.24,\"longitude\":76.89}"))
                        .andExpect(status().isCreated()).andReturn().getResponse().getContentAsString()).get("id").asString());
        mvc.perform(post("/api/v1/booking-requests/" + pendingId + "/cancel")
                        .with(BookingApiTest.as(client, "consumer")).contentType("application/json")
                        .content("{\"reason\":\"секретная причина клиента\"}"))
                .andExpect(status().isOk());
        String partnerBody = mvc.perform(get(partnerListPath() + "?status=cancelled").with(BookingApiTest.as(biz, "business")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[?(@.id=='" + pendingId + "')].cancelledBy").value(org.hamcrest.Matchers.hasItem("consumer")))
                // B5: free text without an explicit category surfaces to the partner only as "other"
                .andExpect(jsonPath("$[?(@.id=='" + pendingId + "')].cancelReasonCategory").value(org.hamcrest.Matchers.hasItem("other")))
                .andExpect(jsonPath("$[?(@.id=='" + pendingId + "')].latitude").value(org.hamcrest.Matchers.hasItem(43.24)))
                .andExpect(jsonPath("$[?(@.id=='" + pendingId + "')].longitude").value(org.hamcrest.Matchers.hasItem(76.89)))
                .andReturn().getResponse().getContentAsString();
        org.assertj.core.api.Assertions.assertThat(partnerBody).doesNotContain("секретная причина клиента");
        org.assertj.core.api.Assertions.assertThat(partner).isNotNull();
    }

    @Test void partnerProfileStartsEmptyUpdatesAndStaysTenantScoped() throws Exception {
        JobFlow f = new JobFlow(mvc);
        JobFlow.Job j = f.jobAtArrived(58);
        mvc.perform(get("/api/v1/partner/profile").with(BookingApiTest.as(j.business(), "business")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("ACTIVE"))
                .andExpect(jsonPath("$.tradeName").doesNotExist());
        String body = "{\"tradeName\":\"Fixture Almaty\",\"description\":\"Сантехника и электрика\",\"city\":\"almaty\","
                + "\"address\":\"ул. Fixture, 12\",\"phone\":\"+77010000000\",\"whatsapp\":\"+77010000001\"}";
        mvc.perform(org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put("/api/v1/partner/profile")
                        .with(BookingApiTest.as(j.business(), "business")).contentType("application/json").content(body))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.tradeName").value("Fixture Almaty"))
                .andExpect(jsonPath("$.city").value("almaty"))
                .andExpect(jsonPath("$.phone").value("+77010000000"));
        mvc.perform(get("/api/v1/partner/profile").with(BookingApiTest.as(j.business(), "business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.description").value("Сантехника и электрика"));
        mvc.perform(org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put("/api/v1/partner/profile")
                        .with(BookingApiTest.as(j.business(), "business")).contentType("application/json")
                        .content(body.replace("\"almaty\"", "\"no-such-city\"")))
                .andExpect(status().isUnprocessableEntity()).andExpect(jsonPath("$.code").value("invalid_city"));
        mvc.perform(org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put("/api/v1/partner/profile")
                        .with(BookingApiTest.as(j.business(), "business")).contentType("application/json")
                        .content(body.replace("+77010000000", "123")))
                .andExpect(status().isBadRequest());
        JobFlow.Job other = f.jobAtArrived(59);
        mvc.perform(get("/api/v1/partner/profile").with(BookingApiTest.as(other.business(), "business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.tradeName").doesNotExist());
        mvc.perform(get("/api/v1/partner/profile").with(BookingApiTest.as(j.client(), "consumer")))
                .andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/partner/profile").with(BookingApiTest.as("biz-nolink-" + BookingApiTest.uid(), "business")))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("not_a_partner"));
    }

    @Test void teamStatsSeparateSlotReviewAndLiveScopes() throws Exception {
        JobFlow flow = new JobFlow(mvc);
        JobFlow.Job j = flow.jobAtArrived(48);
        JobFlow.Job other = flow.jobAtArrived(49);
        var day = java.time.OffsetDateTime.parse(BookingApiTest.slot(48, 10)).toLocalDate();
        String path = "/api/v1/partner/team-stats";
        String period = path + "?from=" + day.minusDays(1) + "&to=" + day.plusDays(1);
        mvc.perform(get(period).with(BookingApiTest.as(j.business(), "business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.busy").value(1))
                .andExpect(jsonPath("$.activeEmployees").value(1)).andExpect(jsonPath("$.free").value(0));
        flow.finish(j);
        jdbc.sql("INSERT INTO review(id, booking_id, consumer_subject, rating, published) VALUES (:id, :b, :c, 4, false)")
                .param("id", UUID.randomUUID()).param("b", j.id()).param("c", j.client()).update();
        var today = java.time.LocalDate.now(java.time.ZoneId.of("Asia/Almaty"));
        String recent = path + "?from=" + today.minusDays(1) + "&to=" + today;
        mvc.perform(get(recent).with(BookingApiTest.as(j.business(), "business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.employees[0].published").value(0));
        jdbc.sql("UPDATE review SET published = true WHERE booking_id = :b").param("b", j.id()).update();
        mvc.perform(get(period).with(BookingApiTest.as(j.business(), "business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.busy").value(0))
                .andExpect(jsonPath("$.free").value(1)).andExpect(jsonPath("$.inactive").value(0))
                .andExpect(jsonPath("$.dailyCompleted.length()").value(3))
                .andExpect(jsonPath("$.dailyCompleted[0]").value(0))
                .andExpect(jsonPath("$.dailyCompleted[1]").value(1))
                .andExpect(jsonPath("$.dailyCompleted[2]").value(0))
                .andExpect(jsonPath("$.completedOrders").value(1))
                .andExpect(jsonPath("$.employees[0].completed").value(1))
                .andExpect(jsonPath("$.ratingAvg").value(org.hamcrest.Matchers.nullValue()));
        mvc.perform(get(recent).with(BookingApiTest.as(j.business(), "business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.employees[0].published").value(1))
                .andExpect(jsonPath("$.ratingAvg").value(4.0)).andExpect(jsonPath("$.completedOrders").value(0));
        mvc.perform(get(period).with(BookingApiTest.as(other.business(), "business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.employees.length()").value(1))
                .andExpect(jsonPath("$.completedOrders").value(0));
        mvc.perform(get(period).with(BookingApiTest.as(j.client(), "consumer"))).andExpect(status().isForbidden());
        mvc.perform(get(period).with(BookingApiTest.as(j.client(), "business"))).andExpect(status().isForbidden());
        for (String query : java.util.List.of("", "?from=x&to=y", "?from=2026-02-30&to=2026-03-01",
                "?from=2026-01-02&to=2026-01-01", "?from=2024-01-01&to=2025-01-01")) {
            mvc.perform(get(path + query).with(BookingApiTest.as(j.business(), "business")))
                    .andExpect(status().isBadRequest()).andExpect(jsonPath("$.code").value("invalid_period"));
        }
        mvc.perform(get(path + "?from=2024-01-01&to=2024-12-31").with(BookingApiTest.as(j.business(), "business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.dailyCompleted.length()").value(366));
    }

    @Test void specialistStatsAggregateCompletedAndPublishedReviewsOnly() throws Exception {
        JobFlow f = new JobFlow(mvc);
        JobFlow.Job j = f.jobAtArrived(48);
        UUID specialist = jdbc.sql("SELECT id FROM specialist WHERE subject = :s").param("s", j.pro()).query(UUID.class).single();
        String stats = "/api/v1/partner/specialists/" + specialist + "/stats";
        mvc.perform(get(stats).with(BookingApiTest.as(j.business(), "business")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.completedOrders").value(0))
                .andExpect(jsonPath("$.activeOrders").value(1))
                .andExpect(jsonPath("$.publishedReviews").value(0))
                .andExpect(jsonPath("$.ratingAvg").value(org.hamcrest.Matchers.nullValue()));
        f.finish(j);
        jdbc.sql("INSERT INTO review(id, booking_id, consumer_subject, rating, published) VALUES (:id, :b, :c, 1, false)")
                .param("id", UUID.randomUUID()).param("b", j.id()).param("c", j.client()).update();
        // an unpublished review does not count yet
        mvc.perform(get(stats).with(BookingApiTest.as(j.business(), "business")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.completedOrders").value(1))
                .andExpect(jsonPath("$.publishedReviews").value(0))
                .andExpect(jsonPath("$.ratingAvg").value(org.hamcrest.Matchers.nullValue()));
        jdbc.sql("UPDATE review SET rating = 5, published = true WHERE booking_id = :b").param("b", j.id()).update();
        String body = mvc.perform(get(stats).with(BookingApiTest.as(j.business(), "business")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.completedOrders").value(1))
                .andExpect(jsonPath("$.activeOrders").value(0))
                .andExpect(jsonPath("$.publishedReviews").value(1))
                .andReturn().getResponse().getContentAsString();
        org.assertj.core.api.Assertions.assertThat(BookingApiTest.JSON.readTree(body).get("ratingAvg").asDouble()).isEqualTo(5.0);
        JobFlow.Job other = f.jobAtArrived(49);
        mvc.perform(get(stats).with(BookingApiTest.as(other.business(), "business")))
                .andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("specialist_not_found"));
        mvc.perform(get("/api/v1/partner/specialists/" + UUID.randomUUID() + "/stats").with(BookingApiTest.as(j.business(), "business")))
                .andExpect(status().isNotFound());
        mvc.perform(get(stats).with(BookingApiTest.as(j.client(), "consumer"))).andExpect(status().isForbidden());
    }

    @Test void serviceStatsCountStoredBookingsByStatus() throws Exception {
        JobFlow f = new JobFlow(mvc);
        JobFlow.Job j = f.jobAtArrived(45);
        String services = mvc.perform(get("/api/v1/partner/services").with(BookingApiTest.as(j.business(), "business")))
                .andExpect(status().isOk()).andReturn().getResponse().getContentAsString();
        String offerId = BookingApiTest.JSON.readTree(services).get(0).get("id").asString();
        String stats = "/api/v1/partner/services/" + offerId + "/stats";
        mvc.perform(get(stats).with(BookingApiTest.as(j.business(), "business")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.ordersTotal").value(1))
                .andExpect(jsonPath("$.activeOrders").value(1))
                .andExpect(jsonPath("$.completedOrders").value(0))
                .andExpect(jsonPath("$.cancelledOrders").value(0))
                .andExpect(jsonPath("$.declinedOrders").value(0));
        f.finish(j);
        mvc.perform(get(stats).with(BookingApiTest.as(j.business(), "business")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.completedOrders").value(1))
                .andExpect(jsonPath("$.activeOrders").value(0));
        JobFlow.Job other = f.jobAtArrived(46);
        mvc.perform(get(stats).with(BookingApiTest.as(other.business(), "business")))
                .andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("service_not_found"));
        mvc.perform(get(stats).with(BookingApiTest.as(j.client(), "consumer"))).andExpect(status().isForbidden());
    }

    @Test void partnerSpecialistProfileFieldsRoundTripAndStayScoped() throws Exception {
        JobFlow f = new JobFlow(mvc);
        JobFlow.Job j = f.jobAtArrived(50);
        String created = mvc.perform(post("/api/v1/partner/specialists").with(BookingApiTest.as(j.business(), "business"))
                        .contentType("application/json")
                        .content("{\"name\":\"Новый Мастер\",\"phone\":\"+77015550000\",\"specialtyRu\":\"Сантехник\",\"experienceYears\":7}"))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.phone").value("+77015550000"))
                .andExpect(jsonPath("$.specialtyRu").value("Сантехник"))
                .andExpect(jsonPath("$.experienceYears").value(7))
                .andReturn().getResponse().getContentAsString();
        String specialistId = BookingApiTest.JSON.readTree(created).get("id").asString();
        // a null optional field leaves the stored value unchanged
        mvc.perform(org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put("/api/v1/partner/specialists/" + specialistId)
                        .with(BookingApiTest.as(j.business(), "business")).contentType("application/json")
                        .content("{\"name\":\"Новый Мастер\",\"active\":true,\"available\":false,\"phone\":\"+77016660000\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.phone").value("+77016660000"))
                .andExpect(jsonPath("$.specialtyRu").value("Сантехник"))
                .andExpect(jsonPath("$.experienceYears").value(7))
                .andExpect(jsonPath("$.available").value(false));
        mvc.perform(org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put("/api/v1/partner/specialists/" + specialistId)
                        .with(BookingApiTest.as(j.business(), "business")).contentType("application/json")
                        .content("{\"name\":\"Новый Мастер\",\"active\":true,\"available\":true,\"phone\":\"123\"}"))
                .andExpect(status().isBadRequest());
        JobFlow.Job other = f.jobAtArrived(47);
        mvc.perform(org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put("/api/v1/partner/specialists/" + specialistId)
                        .with(BookingApiTest.as(other.business(), "business")).contentType("application/json")
                        .content("{\"name\":\"Чужой\",\"active\":true,\"available\":true}"))
                .andExpect(status().isNotFound());
    }

    @Test void specialistScheduleGatesAssignmentButNotTheSlotGrid() throws Exception {
        String uid = BookingApiTest.uid();
        String biz = "biz-" + uid, proSub = "pro-" + uid, client = "c-" + uid;
        UUID partner = java.util.UUID.fromString(BookingApiTest.JSON.readTree(mvc.perform(post("/api/v1/control/partners")
                        .with(BookingApiTest.control()).contentType("application/json")
                        .content("{\"name\":\"F " + biz + "\",\"memberSubject\":\"" + biz + "\"}"))
                        .andExpect(status().isCreated()).andReturn().getResponse().getContentAsString()).get("id").asString());
        UUID specialist = java.util.UUID.fromString(BookingApiTest.JSON.readTree(mvc.perform(post("/api/v1/control/partners/" + partner + "/specialists")
                        .with(BookingApiTest.control()).contentType("application/json")
                        .content("{\"name\":\"Расписание Мастер\",\"memberSubject\":\"" + proSub + "\"}"))
                        .andExpect(status().isCreated()).andReturn().getResponse().getContentAsString()).get("id").asString());
        UUID offer = java.util.UUID.fromString(BookingApiTest.JSON.readTree(mvc.perform(post("/api/v1/partner/services")
                        .with(BookingApiTest.as(biz, "business")).contentType("application/json")
                        .content("{\"city\":\"jobflow-city\",\"title\":\"Электрик\",\"summary\":\"Электрик на дом\",\"categoryId\":\"3f1c0001-0000-4000-8000-000000000001\",\"priceFrom\":8000,"
                                + "\"masterName\":\"Ерлан\",\"included\":[\"Диагностика\"],\"workStart\":\"09:00\",\"workEnd\":\"13:00\",\"slotMinutes\":60}"))
                        .andExpect(status().isCreated()).andReturn().getResponse().getContentAsString()).get("id").asString());
        String slot = BookingApiTest.slot(44, 10);
        int slotWeekday = java.time.LocalDate.parse(slot.substring(0, 10)).getDayOfWeek().getValue();
        UUID booking = java.util.UUID.fromString(BookingApiTest.JSON.readTree(mvc.perform(post("/api/v1/booking-requests")
                        .with(BookingApiTest.as(client, "consumer")).header("Idempotency-Key", "k-" + uid).contentType("application/json")
                        .content("{\"serviceId\":\"" + offer + "\",\"slot\":\"" + slot + "\",\"street\":\"ул. Абая 10\",\"apartment\":\"25\",\"note\":\"x\"}"))
                        .andExpect(status().isCreated()).andReturn().getResponse().getContentAsString()).get("id").asString());
        mvc.perform(post("/api/v1/partner/booking-requests/" + booking + "/confirm").with(BookingApiTest.as(biz, "business")))
                .andExpect(status().isOk());
        String schedulePath = "/api/v1/partner/specialists/" + specialist + "/schedule";
        // empty schedule: no personal restriction yet (covered by the assign below after a window is set)
        mvc.perform(get(schedulePath).with(BookingApiTest.as(biz, "business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.days.length()").value(0));
        int otherWeekday = slotWeekday % 7 + 1;
        mvc.perform(org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put(schedulePath)
                        .with(BookingApiTest.as(biz, "business")).contentType("application/json")
                        .content("{\"days\":[{\"weekday\":" + otherWeekday + ",\"start\":\"09:00\",\"end\":\"18:00\"}]}"))
                .andExpect(status().isOk());
        mvc.perform(post("/api/v1/partner/booking-requests/" + booking + "/assign")
                        .with(BookingApiTest.as(biz, "business")).contentType("application/json")
                        .content("{\"specialistId\":\"" + specialist + "\"}"))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("specialist_not_available"));
        mvc.perform(org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put(schedulePath)
                        .with(BookingApiTest.as(biz, "business")).contentType("application/json")
                        .content("{\"days\":[{\"weekday\":" + slotWeekday + ",\"start\":\"09:00\",\"end\":\"18:00\"}]}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.days[0].weekday").value(slotWeekday));
        mvc.perform(post("/api/v1/partner/booking-requests/" + booking + "/assign")
                        .with(BookingApiTest.as(biz, "business")).contentType("application/json")
                        .content("{\"specialistId\":\"" + specialist + "\"}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("assigned"));
        mvc.perform(org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put(schedulePath)
                        .with(BookingApiTest.as(biz, "business")).contentType("application/json")
                        .content("{\"days\":[{\"weekday\":" + slotWeekday + ",\"start\":\"18:00\",\"end\":\"09:00\"}]}"))
                .andExpect(status().isUnprocessableEntity()).andExpect(jsonPath("$.code").value("invalid_schedule"));
        mvc.perform(org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put(schedulePath)
                        .with(BookingApiTest.as(biz, "business")).contentType("application/json").content("{\"days\":[null]}"))
                .andExpect(status().isBadRequest());
        String otherBiz = "biz-" + BookingApiTest.uid();
        mvc.perform(post("/api/v1/control/partners").with(BookingApiTest.control()).contentType("application/json")
                        .content("{\"name\":\"Other " + otherBiz + "\",\"memberSubject\":\"" + otherBiz + "\"}"))
                .andExpect(status().isCreated());
        mvc.perform(get(schedulePath).with(BookingApiTest.as(otherBiz, "business"))).andExpect(status().isNotFound());
        mvc.perform(get(schedulePath).with(BookingApiTest.as(client, "consumer"))).andExpect(status().isForbidden());
    }

    @Test void decisionDeadlineIs30MinutesAndExpiryAutoDeclinesAndBlocksLateDecision() throws Exception {
        String uid = BookingApiTest.uid();
        String biz = "biz-" + uid, client = "c-" + uid;
        mvc.perform(post("/api/v1/control/partners").with(BookingApiTest.control()).contentType("application/json")
                        .content("{\"name\":\"F " + biz + "\",\"memberSubject\":\"" + biz + "\"}"))
                .andExpect(status().isCreated());
        mvc.perform(post("/api/v1/partner/specialists").with(BookingApiTest.as(biz, "business")).contentType("application/json")
                        .content("{\"name\":\"Мастер " + biz + "\"}"))
                .andExpect(status().isCreated());
        UUID offer = java.util.UUID.fromString(BookingApiTest.JSON.readTree(mvc.perform(post("/api/v1/partner/services")
                        .with(BookingApiTest.as(biz, "business")).contentType("application/json")
                        .content("{\"city\":\"jobflow-city\",\"title\":\"Электрик\",\"summary\":\"Электрик на дом\",\"categoryId\":\"3f1c0001-0000-4000-8000-000000000001\",\"priceFrom\":8000,"
                                + "\"masterName\":\"Ерлан\",\"included\":[\"Диагностика\"],\"workStart\":\"09:00\",\"workEnd\":\"18:00\",\"slotMinutes\":60}"))
                        .andExpect(status().isCreated()).andReturn().getResponse().getContentAsString()).get("id").asString());
        String created = mvc.perform(post("/api/v1/booking-requests")
                        .with(BookingApiTest.as(client, "consumer")).header("Idempotency-Key", "k-" + uid).contentType("application/json")
                        .content("{\"serviceId\":\"" + offer + "\",\"slot\":\"" + BookingApiTest.slot(46, 10) + "\",\"street\":\"ул. Абая 10\",\"apartment\":\"25\",\"note\":\"x\"}"))
                .andExpect(status().isCreated()).andReturn().getResponse().getContentAsString();
        UUID booking = java.util.UUID.fromString(BookingApiTest.JSON.readTree(created).get("id").asString());
        // the partner view carries the server deadline ~30 minutes out
        String partnerBody = mvc.perform(get(partnerListPath()).with(BookingApiTest.as(biz, "business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$[?(@.id=='" + booking + "')].status").value(org.hamcrest.Matchers.hasItem("pending")))
                .andReturn().getResponse().getContentAsString();
        String deadlineText = null;
        for (var item : BookingApiTest.JSON.readTree(partnerBody)) {
            if (booking.toString().equals(item.get("id").asString())) deadlineText = item.get("decisionDeadline").asString();
        }
        var deadline = java.time.OffsetDateTime.parse(org.assertj.core.api.Assertions.assertThat(deadlineText).as("decisionDeadline present").isNotNull().actual());
        var now = java.time.OffsetDateTime.now(java.time.ZoneOffset.UTC);
        org.assertj.core.api.Assertions.assertThat(deadline).isAfter(now.plusMinutes(28)).isBefore(now.plusMinutes(32));
        // force the window shut: a late decision loses to the expiry deterministically
        jdbc.sql("UPDATE booking_request SET decision_deadline_at = now() - interval '1 minute' WHERE id = :id")
                .param("id", booking).update();
        mvc.perform(post("/api/v1/partner/booking-requests/" + booking + "/confirm").with(BookingApiTest.as(biz, "business")))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("decision_deadline_expired"));
        mvc.perform(get(partnerListPath() + "?status=declined").with(BookingApiTest.as(biz, "business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$[?(@.id=='" + booking + "')]").isNotEmpty());
        mvc.perform(get("/api/v1/partner/booking-requests/" + booking + "/events").with(BookingApiTest.as(biz, "business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$[?(@.action=='auto_decline')].actorRole").value(org.hamcrest.Matchers.hasItem("system")));
        // the customer is notified by the system event and sees the declined order
        mvc.perform(get("/api/v1/booking-requests/" + booking).with(BookingApiTest.as(client, "consumer")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("declined"));
        String feed = mvc.perform(get("/api/v1/me/notifications").with(BookingApiTest.as(client, "consumer")))
                .andExpect(status().isOk()).andReturn().getResponse().getContentAsString();
        org.assertj.core.api.Assertions.assertThat(feed).contains("auto_decline");
    }

    @Test void slotWithoutAvailableSpecialistIsUnavailableAndUnbookable() throws Exception {
        String uid = BookingApiTest.uid();
        String biz = "biz-" + uid, client = "c-" + uid;
        mvc.perform(post("/api/v1/control/partners").with(BookingApiTest.control()).contentType("application/json")
                        .content("{\"name\":\"F " + biz + "\",\"memberSubject\":\"" + biz + "\"}"))
                .andExpect(status().isCreated());
        UUID offer = java.util.UUID.fromString(BookingApiTest.JSON.readTree(mvc.perform(post("/api/v1/partner/services")
                        .with(BookingApiTest.as(biz, "business")).contentType("application/json")
                        .content("{\"city\":\"jobflow-city\",\"title\":\"Электрик\",\"summary\":\"Электрик на дом\",\"categoryId\":\"3f1c0001-0000-4000-8000-000000000001\",\"priceFrom\":8000,"
                                + "\"masterName\":\"Ерлан\",\"included\":[\"Диагностика\"],\"workStart\":\"09:00\",\"workEnd\":\"18:00\",\"slotMinutes\":60}"))
                        .andExpect(status().isCreated()).andReturn().getResponse().getContentAsString()).get("id").asString());
        String day = BookingApiTest.slot(47, 10).substring(0, 10);
        String slotsPath = "/api/v1/services/" + offer + "/slots?date=" + day;
        // no specialists at all: every slot is honestly unavailable and booking is refused
        mvc.perform(get(slotsPath).with(BookingApiTest.as(client, "consumer")))
                .andExpect(status().isOk()).andExpect(jsonPath("$[?(@.start=='" + BookingApiTest.slot(47, 10) + "')].available")
                        .value(org.hamcrest.Matchers.hasItem(false)));
        mvc.perform(post("/api/v1/booking-requests").with(BookingApiTest.as(client, "consumer"))
                        .header("Idempotency-Key", "k-" + uid).contentType("application/json")
                        .content("{\"serviceId\":\"" + offer + "\",\"slot\":\"" + BookingApiTest.slot(47, 10) + "\",\"street\":\"ул. Абая 10\",\"apartment\":\"25\",\"note\":\"x\"}"))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("no_specialist_available"));
        // an on-shift specialist without personal hours makes the slot bookable again
        mvc.perform(post("/api/v1/partner/specialists").with(BookingApiTest.as(biz, "business")).contentType("application/json")
                        .content("{\"name\":\"Мастер " + biz + "\"}"))
                .andExpect(status().isCreated());
        mvc.perform(get(slotsPath).with(BookingApiTest.as(client, "consumer")))
                .andExpect(status().isOk()).andExpect(jsonPath("$[?(@.start=='" + BookingApiTest.slot(47, 10) + "')].available")
                        .value(org.hamcrest.Matchers.hasItem(true)));
        mvc.perform(post("/api/v1/booking-requests").with(BookingApiTest.as(client, "consumer"))
                        .header("Idempotency-Key", "k2-" + uid).contentType("application/json")
                        .content("{\"serviceId\":\"" + offer + "\",\"slot\":\"" + BookingApiTest.slot(47, 10) + "\",\"street\":\"ул. Абая 10\",\"apartment\":\"25\",\"note\":\"x\"}"))
                .andExpect(status().isCreated());
    }

    @Test void explicitCancelCategoryReachesPartnerWhileFreeTextDoesNot() throws Exception {
        String uid = BookingApiTest.uid();
        String biz = "biz-" + uid, client = "c-" + uid;
        mvc.perform(post("/api/v1/control/partners").with(BookingApiTest.control()).contentType("application/json")
                        .content("{\"name\":\"F " + biz + "\",\"memberSubject\":\"" + biz + "\"}"))
                .andExpect(status().isCreated());
        mvc.perform(post("/api/v1/partner/specialists").with(BookingApiTest.as(biz, "business")).contentType("application/json")
                        .content("{\"name\":\"Мастер " + biz + "\"}"))
                .andExpect(status().isCreated());
        UUID offer = java.util.UUID.fromString(BookingApiTest.JSON.readTree(mvc.perform(post("/api/v1/partner/services")
                        .with(BookingApiTest.as(biz, "business")).contentType("application/json")
                        .content("{\"city\":\"jobflow-city\",\"title\":\"Электрик\",\"summary\":\"Электрик на дом\",\"categoryId\":\"3f1c0001-0000-4000-8000-000000000001\",\"priceFrom\":8000,"
                                + "\"masterName\":\"Ерлан\",\"included\":[\"Диагностика\"],\"workStart\":\"09:00\",\"workEnd\":\"18:00\",\"slotMinutes\":60}"))
                        .andExpect(status().isCreated()).andReturn().getResponse().getContentAsString()).get("id").asString());
        UUID booking = java.util.UUID.fromString(BookingApiTest.JSON.readTree(mvc.perform(post("/api/v1/booking-requests")
                        .with(BookingApiTest.as(client, "consumer")).header("Idempotency-Key", "k-" + uid).contentType("application/json")
                        .content("{\"serviceId\":\"" + offer + "\",\"slot\":\"" + BookingApiTest.slot(48, 10) + "\",\"street\":\"ул. Абая 10\",\"apartment\":\"25\",\"note\":\"x\"}"))
                        .andExpect(status().isCreated()).andReturn().getResponse().getContentAsString()).get("id").asString());
        mvc.perform(post("/api/v1/booking-requests/" + booking + "/cancel")
                        .with(BookingApiTest.as(client, "consumer")).contentType("application/json")
                        .content("{\"reason\":\"личный секрет клиента\",\"category\":\"changed_plans\"}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.cancelReasonCategory").value("changed_plans"));
        String body = mvc.perform(get(partnerListPath() + "?status=cancelled").with(BookingApiTest.as(biz, "business")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[?(@.id=='" + booking + "')].cancelReasonCategory").value(org.hamcrest.Matchers.hasItem("changed_plans")))
                .andReturn().getResponse().getContentAsString();
        org.assertj.core.api.Assertions.assertThat(body).doesNotContain("личный секрет клиента");
    }

    @Test void maskedCustomerNameAndMockCallSessionNeverExposePhone() throws Exception {
        String uid = BookingApiTest.uid();
        String biz = "biz-" + uid, client = "c-" + uid;
        jdbc.sql("INSERT INTO user_profile(subject, display_name, surname) VALUES (:s, 'Айгерим Нурланова', 'Нурланова')")
                .param("s", client).update();
        mvc.perform(post("/api/v1/control/partners").with(BookingApiTest.control()).contentType("application/json")
                        .content("{\"name\":\"F " + biz + "\",\"memberSubject\":\"" + biz + "\"}"))
                .andExpect(status().isCreated());
        mvc.perform(post("/api/v1/partner/specialists").with(BookingApiTest.as(biz, "business")).contentType("application/json")
                        .content("{\"name\":\"Мастер " + biz + "\"}"))
                .andExpect(status().isCreated());
        UUID offer = java.util.UUID.fromString(BookingApiTest.JSON.readTree(mvc.perform(post("/api/v1/partner/services")
                        .with(BookingApiTest.as(biz, "business")).contentType("application/json")
                        .content("{\"city\":\"jobflow-city\",\"title\":\"Электрик\",\"summary\":\"Электрик на дом\",\"categoryId\":\"3f1c0001-0000-4000-8000-000000000001\",\"priceFrom\":8000,"
                                + "\"masterName\":\"Ерлан\",\"included\":[\"Диагностика\"],\"workStart\":\"09:00\",\"workEnd\":\"18:00\",\"slotMinutes\":60}"))
                        .andExpect(status().isCreated()).andReturn().getResponse().getContentAsString()).get("id").asString());
        UUID booking = java.util.UUID.fromString(BookingApiTest.JSON.readTree(mvc.perform(post("/api/v1/booking-requests")
                        .with(BookingApiTest.as(client, "consumer")).header("Idempotency-Key", "k-" + uid).contentType("application/json")
                        .content("{\"serviceId\":\"" + offer + "\",\"slot\":\"" + BookingApiTest.slot(49, 10) + "\",\"street\":\"ул. Абая 10\",\"apartment\":\"25\",\"note\":\"x\"}"))
                        .andExpect(status().isCreated()).andReturn().getResponse().getContentAsString()).get("id").asString());
        String listBody = mvc.perform(get(partnerListPath()).with(BookingApiTest.as(biz, "business")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[?(@.id=='" + booking + "')].customerName").value(org.hamcrest.Matchers.hasItem("Айгерим Н.")))
                .andReturn().getResponse().getContentAsString();
        org.assertj.core.api.Assertions.assertThat(listBody).doesNotContain("+7").doesNotContain(client);
        String callPath = "/api/v1/partner/booking-requests/" + booking + "/call";
        String first = mvc.perform(post(callPath).with(BookingApiTest.as(biz, "business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.bookingId").value(booking.toString()))
                .andExpect(jsonPath("$.customerName").value("Айгерим Н."))
                .andExpect(jsonPath("$.status").value("requested")).andExpect(jsonPath("$.mode").value("mock"))
                .andReturn().getResponse().getContentAsString();
        org.assertj.core.api.Assertions.assertThat(first).doesNotContain("+7").doesNotContain(client);
        // a second request inside the validity window reuses the same session instead of minting another
        mvc.perform(post(callPath).with(BookingApiTest.as(biz, "business")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.id").value(BookingApiTest.JSON.readTree(first).get("id").asString()));
        // another tenant gets the indistinguishable 404; the consumer role is refused outright
        String otherBiz = "biz-" + BookingApiTest.uid();
        mvc.perform(post("/api/v1/control/partners").with(BookingApiTest.control()).contentType("application/json")
                        .content("{\"name\":\"Other " + otherBiz + "\",\"memberSubject\":\"" + otherBiz + "\"}"))
                .andExpect(status().isCreated());
        mvc.perform(post(callPath).with(BookingApiTest.as(otherBiz, "business"))).andExpect(status().isNotFound());
        mvc.perform(post(callPath).with(BookingApiTest.as(client, "consumer"))).andExpect(status().isForbidden());
    }

    @Test void partnerDisputesListIsScopedFilterableAndValidated() throws Exception {
        JobFlow f = new JobFlow(mvc);
        JobFlow.Job j = f.jobAtArrived(56);
        f.finish(j);
        String created = mvc.perform(post("/api/v1/booking-requests/" + j.id() + "/disputes")
                        .with(BookingApiTest.as(j.client(), "consumer")).contentType("application/json")
                        .content("{\"reason\":\"quality\",\"description\":\"Розетка не работает\"}"))
                .andExpect(status().isCreated()).andReturn().getResponse().getContentAsString();
        String did = BookingApiTest.JSON.readTree(created).get("id").asString();
        mvc.perform(get("/api/v1/partner/disputes").with(BookingApiTest.as(j.business(), "business")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[?(@.id=='" + did + "')].status").value(org.hamcrest.Matchers.hasItem("open")))
                .andExpect(jsonPath("$[?(@.id=='" + did + "')].serviceTitle").value(org.hamcrest.Matchers.hasItem("Электрик")))
                .andExpect(jsonPath("$[?(@.id=='" + did + "')].bookingId").value(org.hamcrest.Matchers.hasItem(j.id().toString())));
        mvc.perform(get("/api/v1/partner/disputes?status=resolved").with(BookingApiTest.as(j.business(), "business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.length()").value(0));
        mvc.perform(get("/api/v1/partner/disputes?status=bogus").with(BookingApiTest.as(j.business(), "business")))
                .andExpect(status().isBadRequest()).andExpect(jsonPath("$.code").value("validation_failed"));
        JobFlow.Job other = f.jobAtArrived(57);
        mvc.perform(get("/api/v1/partner/disputes").with(BookingApiTest.as(other.business(), "business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.length()").value(0));
        mvc.perform(get("/api/v1/partner/disputes").with(BookingApiTest.as(j.client(), "consumer")))
                .andExpect(status().isForbidden());
    }
}
