package com.zangar.homeservices;

import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import tools.jackson.databind.JsonNode;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** The specialist workspace API: own profile and availability, estimate lines, own reviews/disputes, own support. */
@SpringBootTest
@AutoConfigureMockMvc
class ProWorkspaceApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    private static String uid() { return BookingApiTest.uid(); }

    private JsonNode body(MvcResult r) throws Exception { return BookingApiTest.JSON.readTree(r.getResponse().getContentAsString()); }

    private record Team(String business, String pro, String client, UUID partner, UUID specialist, UUID offer) {}

    private Team team() throws Exception {
        String biz = "biz-" + uid(), pro = "pro-" + uid(), client = "c-" + uid();
        UUID partner = UUID.fromString(body(mvc.perform(post("/api/v1/control/partners").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"name\":\"PW " + biz + "\",\"memberSubject\":\"" + biz + "\"}")).andExpect(status().isCreated()).andReturn()).get("id").asString());
        UUID spec = UUID.fromString(body(mvc.perform(post("/api/v1/control/partners/" + partner + "/specialists").with(BookingApiTest.control())
                .contentType("application/json").content("{\"name\":\"Мастер " + pro + "\",\"memberSubject\":\"" + pro + "\"}"))
                .andExpect(status().isCreated()).andReturn()).get("id").asString());
        UUID offer = UUID.fromString(body(mvc.perform(post("/api/v1/partner/services").with(BookingApiTest.as(biz, "business")).contentType("application/json")
                .content("""
                        {"city":"almaty","title":"Сантехник PW","summary":"Сантехник на дом","categoryId":"3f1c0001-0000-4000-8000-000000000001","priceFrom":8000,"masterName":"Ерлан",
                         "included":["Диагностика"],"workStart":"09:00","workEnd":"13:00","slotMinutes":60}"""))
                .andExpect(status().isCreated()).andReturn()).get("id").asString());
        return new Team(biz, pro, client, partner, spec, offer);
    }

    /** Creates a booking of the team's offer and assigns it to the team's specialist (`assigned`). */
    private UUID assignedJob(Team t, int day, int hour) throws Exception {
        UUID id = UUID.fromString(body(mvc.perform(post("/api/v1/booking-requests").with(BookingApiTest.as(t.client(), "consumer")).header("Idempotency-Key", "k-" + uid())
                .contentType("application/json")
                .content("""
                        {"serviceId":"%s","slot":"%s","street":"ул. Абая 10","apartment":"25","note":"x"}""".formatted(t.offer(), BookingApiTest.slot(day, hour))))
                .andExpect(status().isCreated()).andReturn()).get("id").asString());
        mvc.perform(post("/api/v1/partner/booking-requests/" + id + "/confirm").with(BookingApiTest.as(t.business(), "business"))).andExpect(status().isOk());
        mvc.perform(post("/api/v1/partner/booking-requests/" + id + "/assign").with(BookingApiTest.as(t.business(), "business")).contentType("application/json")
                .content("{\"specialistId\":\"" + t.specialist() + "\"}")).andExpect(status().isOk());
        return id;
    }

    private void proAct(Team t, String action, UUID id) throws Exception {
        if (action.equals("complete")) JobFlow.agreePrice(mvc, t.pro(), t.client(), id);
        mvc.perform(post("/api/v1/pro/jobs/" + id + "/" + action).with(BookingApiTest.as(t.pro(), "pro"))).andExpect(status().isOk());
    }

    private UUID completedJob(Team t, int day) throws Exception {
        UUID id = assignedJob(t, day, 10);
        proAct(t, "accept", id);
        proAct(t, "depart", id);
        proAct(t, "arrive", id);
        proAct(t, "start", id);
        proAct(t, "complete", id);
        return id;
    }

    @Test void meAvailabilityAndDeactivation() throws Exception {
        Team t = team();
        // The company fills the partner-editable specialty; the specialist reads it on /pro/me.
        mvc.perform(put("/api/v1/partner/specialists/" + t.specialist()).with(BookingApiTest.as(t.business(), "business"))
                .contentType("application/json")
                .content("{\"name\":\"Мастер " + t.pro() + "\",\"active\":true,\"available\":true,"
                        + "\"specialtyRu\":\"Сантехник\",\"specialtyKk\":\"Сантехник\",\"specialtyEn\":\"Plumber\",\"experienceYears\":7}"))
                .andExpect(status().isOk());
        mvc.perform(get("/api/v1/pro/me").with(BookingApiTest.as(t.pro(), "pro")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.name").value("Мастер " + t.pro()))
                .andExpect(jsonPath("$.partnerName").value("PW " + t.business()))
                .andExpect(jsonPath("$.active").value(true))
                .andExpect(jsonPath("$.available").value(true))
                .andExpect(jsonPath("$.publishedReviews").value(0))
                .andExpect(jsonPath("$.ratingAvg").value(org.hamcrest.Matchers.nullValue()))
                .andExpect(jsonPath("$.completedJobs").value(0))
                .andExpect(jsonPath("$.specialtyRu").value("Сантехник"))
                .andExpect(jsonPath("$.specialtyKk").value("Сантехник"))
                .andExpect(jsonPath("$.specialtyEn").value("Plumber"))
                .andExpect(jsonPath("$.verified").value(false))
                .andExpect(jsonPath("$.experienceYears").value(7));
        // Control marks the profile verified; the specialist then reads it on /pro/me.
        mvc.perform(put("/api/v1/control/specialists/" + t.specialist() + "/verification")
                        .with(BookingApiTest.control()).contentType("application/json")
                        .content("{\"verified\":true}"))
                .andExpect(status().isNoContent());
        mvc.perform(get("/api/v1/pro/me").with(BookingApiTest.as(t.pro(), "pro")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.verified").value(true));
        mvc.perform(put("/api/v1/pro/availability").with(BookingApiTest.as(t.pro(), "pro")).contentType("application/json")
                .content("{\"available\":false}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.available").value(false));
        mvc.perform(get("/api/v1/pro/me").with(BookingApiTest.as(t.pro(), "pro")))
                .andExpect(jsonPath("$.available").value(false));
        // unlinked specialist: the established code; other roles are refused by the role rule
        mvc.perform(get("/api/v1/pro/me").with(BookingApiTest.as("pro-unlinked", "pro")))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("not_a_specialist"));
        mvc.perform(get("/api/v1/pro/me").with(BookingApiTest.as(t.client(), "consumer"))).andExpect(status().isForbidden());
        // deactivated by the company: a distinct code everywhere, no protected functionality
        mvc.perform(put("/api/v1/partner/specialists/" + t.specialist()).with(BookingApiTest.as(t.business(), "business"))
                .contentType("application/json").content("{\"name\":\"Мастер " + t.pro() + "\",\"active\":false,\"available\":true}"))
                .andExpect(status().isOk());
        mvc.perform(get("/api/v1/pro/me").with(BookingApiTest.as(t.pro(), "pro")))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("specialist_deactivated"));
        mvc.perform(get("/api/v1/pro/jobs").with(BookingApiTest.as(t.pro(), "pro")))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("specialist_deactivated"));
        mvc.perform(put("/api/v1/pro/availability").with(BookingApiTest.as(t.pro(), "pro")).contentType("application/json")
                .content("{\"available\":true}"))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("specialist_deactivated"));
    }

    @Test void restrictedSpecialistKeepsSupportOnly() throws Exception {
        Team t = team();
        // only Control may restrict (ref 8, ADR-011); the employing partner cannot
        mvc.perform(put("/api/v1/control/specialists/" + t.specialist() + "/restriction")
                        .with(BookingApiTest.as(t.business(), "business")).contentType("application/json")
                        .content("{\"restricted\":true,\"reason\":\"test\"}"))
                .andExpect(status().isForbidden());
        mvc.perform(put("/api/v1/control/specialists/" + t.specialist() + "/restriction")
                        .with(BookingApiTest.control()).contentType("application/json")
                        .content("{\"restricted\":true,\"reason\":\"test\"}"))
                .andExpect(status().isNoContent());
        // working endpoints answer the dedicated code (deactivation still wins over restriction)
        mvc.perform(get("/api/v1/pro/me").with(BookingApiTest.as(t.pro(), "pro")))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("account_restricted"));
        mvc.perform(get("/api/v1/pro/jobs").with(BookingApiTest.as(t.pro(), "pro")))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("account_restricted"));
        mvc.perform(put("/api/v1/pro/availability").with(BookingApiTest.as(t.pro(), "pro")).contentType("application/json")
                        .content("{\"available\":true}"))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("account_restricted"));
        mvc.perform(get("/api/v1/pro/jobs/" + UUID.randomUUID() + "/payment").with(BookingApiTest.as(t.pro(), "pro")))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("account_restricted"));
        // support stays available while restricted (the ref-8 screen's CTA must not dead-end)
        UUID sid = UUID.randomUUID();
        mvc.perform(put("/api/v1/pro/support-requests/" + sid).with(BookingApiTest.as(t.pro(), "pro")).contentType("application/json")
                        .content("{\"category\":\"app\",\"message\":\"Почему ограничен доступ?\"}"))
                .andExpect(status().isCreated());
        mvc.perform(post("/api/v1/pro/support-requests/" + sid + "/messages").with(BookingApiTest.as(t.pro(), "pro")).contentType("application/json")
                        .content("{\"id\":\"" + UUID.randomUUID() + "\",\"body\":\"Жду проверки данных\"}"))
                .andExpect(status().isCreated());
        // the partner sees the restriction state on its roster
        mvc.perform(get("/api/v1/partner/specialists").with(BookingApiTest.as(t.business(), "business")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[?(@.id=='" + t.specialist() + "')].restricted").value(org.hamcrest.Matchers.hasItem(true)));
        // unknown specialist is a clean 404; lifting the restriction restores access
        mvc.perform(put("/api/v1/control/specialists/" + UUID.randomUUID() + "/restriction")
                        .with(BookingApiTest.control()).contentType("application/json")
                        .content("{\"restricted\":true,\"reason\":\"test\"}"))
                .andExpect(status().isNotFound());
        mvc.perform(put("/api/v1/control/specialists/" + t.specialist() + "/restriction")
                        .with(BookingApiTest.control()).contentType("application/json")
                        .content("{\"restricted\":false,\"reason\":\"test\"}"))
                .andExpect(status().isNoContent());
        mvc.perform(get("/api/v1/pro/me").with(BookingApiTest.as(t.pro(), "pro")))
                .andExpect(status().isOk());
    }

    @Test void proCanRequestCallForOwnJobOnly() throws Exception {
        Team t = team();
        UUID id = assignedJob(t, 44, 10);
        // slotEnd is the slot start plus the booked 60-minute duration (API 1.69.0);
        // startedAt stays null until the work actually starts (API 1.70.0)
        mvc.perform(get("/api/v1/pro/jobs").with(BookingApiTest.as(t.pro(), "pro")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[0].slot").value(BookingApiTest.slot(44, 10)))
                .andExpect(jsonPath("$[0].slotEnd").value(BookingApiTest.slot(44, 11)))
                .andExpect(jsonPath("$[0].startedAt").value(org.hamcrest.Matchers.nullValue()))
                .andExpect(jsonPath("$[0].acceptedAt").value(org.hamcrest.Matchers.nullValue()))
                .andExpect(jsonPath("$[0].enRouteAt").value(org.hamcrest.Matchers.nullValue()))
                .andExpect(jsonPath("$[0].arrivedAt").value(org.hamcrest.Matchers.nullValue()));
        mvc.perform(post("/api/v1/pro/jobs/" + id + "/call").with(BookingApiTest.as(t.pro(), "pro")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.bookingId").value(id.toString()))
                .andExpect(jsonPath("$.status").value("requested"))
                .andExpect(jsonPath("$.mode").value("mock"));
        // a still-valid session is reused, not duplicated
        String first = body(mvc.perform(post("/api/v1/pro/jobs/" + id + "/call").with(BookingApiTest.as(t.pro(), "pro")))
                .andExpect(status().isOk()).andReturn()).get("id").asString();
        String again = body(mvc.perform(post("/api/v1/pro/jobs/" + id + "/call").with(BookingApiTest.as(t.pro(), "pro")))
                .andExpect(status().isOk()).andReturn()).get("id").asString();
        assertThat(again).isEqualTo(first);
        // another specialist cannot open a call session on someone else's job; consumers are refused by role
        Team other = team();
        mvc.perform(post("/api/v1/pro/jobs/" + id + "/call").with(BookingApiTest.as(other.pro(), "pro")))
                .andExpect(status().isNotFound());
        mvc.perform(post("/api/v1/pro/jobs/" + id + "/call").with(BookingApiTest.as(t.client(), "consumer")))
                .andExpect(status().isForbidden());
        // once the work starts, startedAt carries the in_progress event time (ref 33 timer)
        proAct(t, "accept", id);
        proAct(t, "depart", id);
        proAct(t, "arrive", id);
        proAct(t, "start", id);
        mvc.perform(get("/api/v1/pro/jobs").with(BookingApiTest.as(t.pro(), "pro")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[0].startedAt").isNotEmpty())
                .andExpect(jsonPath("$[0].acceptedAt").isNotEmpty())
                .andExpect(jsonPath("$[0].enRouteAt").isNotEmpty())
                .andExpect(jsonPath("$[0].arrivedAt").isNotEmpty());
        // a closed job gives no new connection to the customer
        proAct(t, "complete", id);
        mvc.perform(post("/api/v1/pro/jobs/" + id + "/call").with(BookingApiTest.as(t.pro(), "pro")))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("invalid_state"));
    }

    private static final String LINES = """
            {"kind":"estimate","title":"Ремонт смесителя","amountTenge":15000,"lines":[
             {"kind":"service","title":"Замена смесителя","qty":1,"unit":"услуга","unitPriceTenge":12000},
             {"kind":"material","title":"Лента ФУМ","qty":2,"unit":"шт","unitPriceTenge":1500}]}""";

    @Test void estimateLinesArePricedAndChecked() throws Exception {
        Team t = team();
        UUID id = assignedJob(t, 21, 10);
        // lines are accepted only after arrival, like any proposal
        mvc.perform(post("/api/v1/pro/jobs/" + id + "/estimates").with(BookingApiTest.as(t.pro(), "pro")).contentType("application/json").content(LINES))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("invalid_state"));
        proAct(t, "accept", id);
        proAct(t, "depart", id);
        proAct(t, "arrive", id);
        // the announced amount must equal the sum of the lines
        mvc.perform(post("/api/v1/pro/jobs/" + id + "/estimates").with(BookingApiTest.as(t.pro(), "pro")).contentType("application/json")
                .content(LINES.replace("15000", "14000")))
                .andExpect(status().isUnprocessableEntity()).andExpect(jsonPath("$.code").value("estimate_amount_mismatch"));
        var created = body(mvc.perform(post("/api/v1/pro/jobs/" + id + "/estimates").with(BookingApiTest.as(t.pro(), "pro")).contentType("application/json").content(LINES))
                .andExpect(status().isCreated()).andReturn());
        org.assertj.core.api.Assertions.assertThat(created.get("lines")).hasSize(2);
        org.assertj.core.api.Assertions.assertThat(created.get("lines").get(1).get("lineTotalTenge").asInt()).isEqualTo(3000);
        org.assertj.core.api.Assertions.assertThat(created.get("lines").get(0).get("position").asInt()).isEqualTo(1);
        // the customer sees the same breakdown
        mvc.perform(get("/api/v1/booking-requests/" + id + "/estimates").with(BookingApiTest.as(t.client(), "consumer")))
                .andExpect(status().isOk()).andExpect(jsonPath("$[0].lines.length()").value(2))
                .andExpect(jsonPath("$[0].lines[1].title").value("Лента ФУМ"));
        // a legacy single-amount proposal still works and reports no lines
        UUID eid = UUID.fromString(created.get("id").asString());
        mvc.perform(post("/api/v1/pro/jobs/" + id + "/estimates/" + eid + "/withdraw").with(BookingApiTest.as(t.pro(), "pro"))).andExpect(status().isOk());
        mvc.perform(post("/api/v1/pro/jobs/" + id + "/estimates").with(BookingApiTest.as(t.pro(), "pro")).contentType("application/json")
                .content("{\"kind\":\"estimate\",\"title\":\"Без строк\",\"amountTenge\":5000}"))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.lines.length()").value(0));
    }

    @Test void reviewsAndDisputesAreOwnJobsOnly() throws Exception {
        Team t = team(), other = team();
        UUID id = completedJob(t, 22);
        mvc.perform(post("/api/v1/booking-requests/" + id + "/review").with(BookingApiTest.as(t.client(), "consumer")).contentType("application/json")
                .content("{\"rating\":5,\"comment\":\"Отлично\",\"quality\":true}")).andExpect(status().isCreated());
        mvc.perform(get("/api/v1/pro/reviews").with(BookingApiTest.as(t.pro(), "pro")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.length()").value(1))
                .andExpect(jsonPath("$[0].rating").value(5)).andExpect(jsonPath("$[0].published").value(false))
                .andExpect(jsonPath("$[0].serviceTitle").value("Сантехник PW"));
        mvc.perform(get("/api/v1/pro/reviews").with(BookingApiTest.as(other.pro(), "pro")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.length()").value(0));
        mvc.perform(get("/api/v1/pro/me").with(BookingApiTest.as(t.pro(), "pro")))
                .andExpect(jsonPath("$.totalReviews").value(1)).andExpect(jsonPath("$.publishedReviews").value(0))
                .andExpect(jsonPath("$.completedJobs").value(1));

        UUID dispute = UUID.fromString(body(mvc.perform(post("/api/v1/booking-requests/" + id + "/disputes").with(BookingApiTest.as(t.client(), "consumer"))
                .contentType("application/json").content("{\"reason\":\"quality\",\"description\":\"Не устраивает качество\"}"))
                .andExpect(status().isCreated()).andReturn()).get("id").asString());
        mvc.perform(get("/api/v1/pro/disputes").with(BookingApiTest.as(t.pro(), "pro")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.length()").value(1))
                .andExpect(jsonPath("$[0].status").value("open")).andExpect(jsonPath("$[0].reason").value("quality"));
        mvc.perform(get("/api/v1/pro/disputes").with(BookingApiTest.as(other.pro(), "pro")))
                .andExpect(jsonPath("$.length()").value(0));
        mvc.perform(post("/api/v1/pro/disputes/" + dispute + "/messages").with(BookingApiTest.as(t.pro(), "pro")).contentType("application/json")
                .content("{\"id\":\"" + UUID.randomUUID() + "\",\"body\":\"Приеду и исправлю завтра\"}"))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.authorRole").value("pro"));
        mvc.perform(get("/api/v1/pro/disputes/" + dispute + "/messages").with(BookingApiTest.as(t.pro(), "pro")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.length()").value(1));
        mvc.perform(get("/api/v1/pro/disputes/" + dispute + "/messages").with(BookingApiTest.as(other.pro(), "pro")))
                .andExpect(status().isNotFound());
        mvc.perform(post("/api/v1/pro/disputes/" + dispute + "/messages").with(BookingApiTest.as(t.client(), "consumer")).contentType("application/json")
                .content("{\"id\":\"" + UUID.randomUUID() + "\",\"body\":\"x\"}")).andExpect(status().isForbidden());
    }

    @Test void proSupportRescheduleAndProblemReports() throws Exception {
        Team t = team(), other = team();
        UUID id = assignedJob(t, 23, 10);
        UUID sid = UUID.randomUUID();
        String create = "{\"category\":\"app\",\"message\":\"Не могу открыть заказ\"}";
        mvc.perform(put("/api/v1/pro/support-requests/" + sid).with(BookingApiTest.as(t.pro(), "pro")).contentType("application/json").content(create))
                .andExpect(status().isCreated());
        mvc.perform(put("/api/v1/pro/support-requests/" + sid).with(BookingApiTest.as(t.pro(), "pro")).contentType("application/json").content(create))
                .andExpect(status().isOk()); // idempotent replay
        mvc.perform(get("/api/v1/pro/support-requests").with(BookingApiTest.as(t.pro(), "pro")))
                .andExpect(jsonPath("$.length()").value(1));
        mvc.perform(post("/api/v1/pro/support-requests/" + sid + "/messages").with(BookingApiTest.as(t.pro(), "pro")).contentType("application/json")
                .content("{\"id\":\"" + UUID.randomUUID() + "\",\"body\":\"Заказ открывается, спасибо\"}"))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.authorRole").value("pro"));
        // a rejected photo leaves nothing behind: the same message id is still free and the retry creates it
        String rejected = UUID.randomUUID().toString();
        mvc.perform(post("/api/v1/pro/support-requests/" + sid + "/messages").with(BookingApiTest.as(t.pro(), "pro")).contentType("application/json")
                        .content("{\"id\":\"" + rejected + "\",\"body\":\"Фото во вложении\",\"photoIds\":[\"" + UUID.randomUUID() + "\"]}"))
                .andExpect(status().isUnprocessableEntity()).andExpect(jsonPath("$.code").value("invalid_photos"));
        mvc.perform(get("/api/v1/pro/support-requests/" + sid + "/messages").with(BookingApiTest.as(t.pro(), "pro")))
                .andExpect(jsonPath("$[?(@.id=='" + rejected + "')]").isEmpty());
        mvc.perform(post("/api/v1/pro/support-requests/" + sid + "/messages").with(BookingApiTest.as(t.pro(), "pro")).contentType("application/json")
                        .content("{\"id\":\"" + rejected + "\",\"body\":\"Фото во вложении\"}"))
                .andExpect(status().isCreated());
        mvc.perform(get("/api/v1/pro/support-requests/" + sid).with(BookingApiTest.as(other.pro(), "pro"))).andExpect(status().isNotFound());
        mvc.perform(get("/api/v1/pro/support-requests").with(BookingApiTest.as("pro-unlinked", "pro")))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("not_a_specialist"));

        // reschedule request on an assigned job: a recorded support request plus an audit event
        mvc.perform(post("/api/v1/pro/jobs/" + id + "/reschedule-request").with(BookingApiTest.as(t.pro(), "pro")).contentType("application/json")
                .content("{\"requestedSlot\":\"" + BookingApiTest.slot(25, 10) + "\",\"reason\":\"Нужны материалы\"}"))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.bookingId").value(id.toString()))
                .andExpect(jsonPath("$.category").value("order"));
        mvc.perform(get("/api/v1/control/booking-requests/" + id + "/events").with(BookingApiTest.control()))
                .andExpect(jsonPath("$[?(@.action=='reschedule_requested')]").isNotEmpty());
        mvc.perform(post("/api/v1/pro/jobs/" + id + "/reschedule-request").with(BookingApiTest.as(t.pro(), "pro")).contentType("application/json")
                .content("{\"requestedSlot\":\"" + BookingApiTest.slot(-1, 10) + "\"}"))
                .andExpect(status().isUnprocessableEntity()).andExpect(jsonPath("$.code").value("invalid_slot"));
        mvc.perform(post("/api/v1/pro/jobs/" + id + "/reschedule-request").with(BookingApiTest.as(other.pro(), "pro")).contentType("application/json")
                .content("{\"requestedSlot\":\"" + BookingApiTest.slot(25, 10) + "\"}")).andExpect(status().isNotFound());

        // problem report while the job is active
        mvc.perform(post("/api/v1/pro/jobs/" + id + "/problem").with(BookingApiTest.as(t.pro(), "pro")).contentType("application/json")
                .content("{\"reason\":\"materials\",\"comment\":\"Нужен второй смеситель, у клиента нет\"}"))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.bookingId").value(id.toString()));
        mvc.perform(get("/api/v1/control/booking-requests/" + id + "/events").with(BookingApiTest.control()))
                .andExpect(jsonPath("$[?(@.action=='problem_reported')]").isNotEmpty());
        // the company sees what its specialist asked for, without any subject
        mvc.perform(get("/api/v1/partner/booking-requests/" + id + "/events").with(BookingApiTest.as(t.business(), "business")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[?(@.action=='reschedule_requested')].requestedSlot").isNotEmpty())
                .andExpect(jsonPath("$[?(@.action=='problem_reported')].problemReason").value("materials"))
                .andExpect(jsonPath("$[?(@.action=='problem_reported')].requestedSlot").value(org.hamcrest.Matchers.contains(org.hamcrest.Matchers.nullValue())));
        // attaching a foreign job to a support request is indistinguishable from a missing one
        mvc.perform(put("/api/v1/pro/support-requests/" + UUID.randomUUID()).with(BookingApiTest.as(other.pro(), "pro")).contentType("application/json")
                .content("{\"category\":\"order\",\"bookingId\":\"" + id + "\",\"message\":\"Чужой заказ\"}"))
                .andExpect(status().isNotFound());
        // QA-0022: a send repeated after a lost answer returns the same unanswered request and records nothing twice
        String[] sends = new String[2];
        for (int i = 0; i < 2; i++) {
            sends[i] = com.jayway.jsonpath.JsonPath.read(mvc.perform(post("/api/v1/pro/jobs/" + id + "/problem").with(BookingApiTest.as(t.pro(), "pro")).contentType("application/json")
                            .content("{\"reason\":\"materials\",\"comment\":\"Повтор после обрыва связи\"}"))
                    .andExpect(status().isCreated()).andReturn().getResponse().getContentAsString(java.nio.charset.StandardCharsets.UTF_8), "$.id");
        }
        org.assertj.core.api.Assertions.assertThat(sends[1]).isEqualTo(sends[0]);
        mvc.perform(get("/api/v1/control/booking-requests/" + id + "/events").with(BookingApiTest.control()))
                .andExpect(jsonPath("$[?(@.action=='problem_reported')]", org.hamcrest.Matchers.hasSize(2)));
    }

    @Test void jobCarriesCustomerMapPointAndCompanyScheduleIsReadable() throws Exception {
        Team t = team(), other = team();
        // a booking with a map point: the specialist sees the coordinates to show the address on a map
        UUID id = UUID.fromString(body(mvc.perform(post("/api/v1/booking-requests").with(BookingApiTest.as(t.client(), "consumer")).header("Idempotency-Key", "k-" + uid())
                .contentType("application/json")
                .content("""
                        {"serviceId":"%s","slot":"%s","street":"ул. Абая 10","apartment":"25","latitude":43.24,"longitude":76.89}""".formatted(t.offer(), BookingApiTest.slot(26, 10))))
                .andExpect(status().isCreated()).andReturn()).get("id").asString());
        mvc.perform(post("/api/v1/partner/booking-requests/" + id + "/confirm").with(BookingApiTest.as(t.business(), "business"))).andExpect(status().isOk());
        mvc.perform(post("/api/v1/partner/booking-requests/" + id + "/assign").with(BookingApiTest.as(t.business(), "business")).contentType("application/json")
                .content("{\"specialistId\":\"" + t.specialist() + "\"}")).andExpect(status().isOk());
        mvc.perform(get("/api/v1/pro/jobs").with(BookingApiTest.as(t.pro(), "pro")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[?(@.id=='" + id + "')].latitude").value(org.hamcrest.Matchers.contains(43.24)))
                .andExpect(jsonPath("$[?(@.id=='" + id + "')].longitude").value(org.hamcrest.Matchers.contains(76.89)));
        // another specialist never sees it; their list has no such job
        mvc.perform(get("/api/v1/pro/jobs").with(BookingApiTest.as(other.pro(), "pro")))
                .andExpect(jsonPath("$[?(@.id=='" + id + "')]").isEmpty());

        // the company's working schedule is readable (not writable) by its specialist
        mvc.perform(put("/api/v1/partner/schedule").with(BookingApiTest.as(t.business(), "business")).contentType("application/json")
                .content("{\"days\":[{\"weekday\":1,\"start\":\"09:00\",\"end\":\"18:00\"},{\"weekday\":3,\"start\":\"10:00\",\"end\":\"19:00\"}]}"))
                .andExpect(status().isOk());
        mvc.perform(get("/api/v1/pro/schedule").with(BookingApiTest.as(t.pro(), "pro")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.days.length()").value(2))
                .andExpect(jsonPath("$.days[0].weekday").value(1))
                .andExpect(jsonPath("$.days[0].start").value("09:00"))
                .andExpect(jsonPath("$.days[1].end").value("19:00"))
                .andExpect(jsonPath("$.ownDays.length()").value(0));
        mvc.perform(put("/api/v1/partner/specialists/" + t.specialist() + "/schedule").with(BookingApiTest.as(t.business(), "business"))
                        .contentType("application/json").content("{\"days\":[{\"weekday\":3,\"start\":\"12:00\",\"end\":\"16:00\"}]}"))
                .andExpect(status().isOk());
        mvc.perform(get("/api/v1/pro/schedule").with(BookingApiTest.as(t.pro(), "pro")))
                .andExpect(jsonPath("$.ownDays[0].weekday").value(3)).andExpect(jsonPath("$.ownDays[0].start").value("12:00"));
        // a specialist of a partner without a schedule sees the empty (every-day) schedule
        mvc.perform(get("/api/v1/pro/schedule").with(BookingApiTest.as(other.pro(), "pro")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.days.length()").value(0));
        mvc.perform(get("/api/v1/pro/schedule").with(BookingApiTest.as("pro-unlinked", "pro")))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("not_a_specialist"));
        mvc.perform(get("/api/v1/pro/schedule").with(BookingApiTest.as(t.client(), "consumer"))).andExpect(status().isForbidden());
    }
}
