package com.zangar.homeservices;

import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import tools.jackson.databind.ObjectMapper;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** The partner edits its own offer: price and texts freely, the schedule only while no future request holds a slot; tenants are isolated. */
@SpringBootTest
@AutoConfigureMockMvc
class PartnerServiceEditApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    static final ObjectMapper JSON = new ObjectMapper();

    private String partner() throws Exception {
        String sub = "biz-" + UUID.randomUUID().toString().substring(0, 12);
        mvc.perform(post("/api/v1/control/partners").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"name\":\"Master " + sub + "\",\"memberSubject\":\"" + sub + "\"}")).andExpect(status().isCreated());
        // Bookable slots need an available specialist (B10 availability).
        mvc.perform(post("/api/v1/partner/specialists").with(BookingApiTest.as(sub, "business")).contentType("application/json")
                .content("{\"name\":\"Мастер " + sub + "\"}")).andExpect(status().isCreated());
        return sub;
    }

    private UUID offer(String business) throws Exception {
        MvcResult r = mvc.perform(post("/api/v1/partner/services").with(BookingApiTest.as(business, "business")).contentType("application/json")
                .content("""
                        {"city":"almaty","title":"Электрик","summary":"Электрик на дом","categoryId":"3f1c0001-0000-4000-8000-000000000001","priceFrom":8000,"masterName":"Ерлан",
                         "included":["Выезд"],"workStart":"09:00","workEnd":"13:00","slotMinutes":60,"rating":4.8,"reviews":12}"""))
                .andExpect(status().isCreated()).andReturn();
        return UUID.fromString(JSON.readTree(r.getResponse().getContentAsString()).get("id").asString());
    }

    static String body(int price, String start, String end, int slot) {
        return "{\"title\":\"  Электрик плюс  \",\"summary\":\"Новое описание\",\"priceFrom\":" + price + ",\"masterName\":\"Ерлан Б.\",\"included\":[\"Выезд\",\"Диагностика\"],"
                + "\"workStart\":\"" + start + "\",\"workEnd\":\"" + end + "\",\"slotMinutes\":" + slot + "}";
    }

    @Test void editChangesPriceAndTextsKeepsCityRatingAndShowsInCatalog() throws Exception {
        String biz = partner();
        UUID id = offer(biz);
        mvc.perform(put("/api/v1/partner/services/" + id).with(BookingApiTest.as(biz, "business")).contentType("application/json").content(body(9500, "09:00", "13:00", 60)))
                .andExpect(status().isOk()).andExpect(jsonPath("$.priceFrom").value(9500)).andExpect(jsonPath("$.title").value("Электрик плюс"))
                .andExpect(jsonPath("$.included.length()").value(2)).andExpect(jsonPath("$.city").value("almaty"))
                .andExpect(jsonPath("$.master.rating").doesNotExist()).andExpect(jsonPath("$.active").value(true));
        // The customer catalog shows the new price at once.
        mvc.perform(get("/api/v1/services/" + id).with(BookingApiTest.as("c-" + UUID.randomUUID(), "consumer"))).andExpect(status().isOk()).andExpect(jsonPath("$.priceFrom").value(9500));
        // Without a booking the schedule may change.
        mvc.perform(put("/api/v1/partner/services/" + id).with(BookingApiTest.as(biz, "business")).contentType("application/json").content(body(9500, "10:00", "14:00", 30)))
                .andExpect(status().isOk()).andExpect(jsonPath("$.hours.start").value("10:00")).andExpect(jsonPath("$.slotMinutes").value(30));
        mvc.perform(put("/api/v1/partner/services/" + id).with(BookingApiTest.as(biz, "business")).contentType("application/json").content(body(9500, "14:00", "10:00", 30)))
                .andExpect(status().isUnprocessableEntity()).andExpect(jsonPath("$.code").value("invalid_hours"));
        mvc.perform(put("/api/v1/partner/services/" + id).with(BookingApiTest.as(biz, "business")).contentType("application/json").content(body(-1, "10:00", "14:00", 30)))
                .andExpect(status().isBadRequest());
    }

    @Test void scheduleIsLockedWhileAFutureRequestHoldsASlot_priceStaysEditable() throws Exception {
        String biz = partner();
        UUID id = offer(biz);
        String consumer = "c-" + UUID.randomUUID().toString().substring(0, 12);
        mvc.perform(post("/api/v1/booking-requests").with(BookingApiTest.as(consumer, "consumer")).header("Idempotency-Key", "k-" + UUID.randomUUID()).contentType("application/json")
                .content("""
                        {"serviceId":"%s","slot":"%s","street":"ул. Абая 10","apartment":"25"}""".formatted(id, BookingApiTest.slot(3, 10)))).andExpect(status().isCreated());
        mvc.perform(put("/api/v1/partner/services/" + id).with(BookingApiTest.as(biz, "business")).contentType("application/json").content(body(8000, "10:00", "14:00", 60)))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("schedule_locked"));
        // Same schedule, new price: allowed.
        mvc.perform(put("/api/v1/partner/services/" + id).with(BookingApiTest.as(biz, "business")).contentType("application/json").content(body(7000, "09:00", "13:00", 60)))
                .andExpect(status().isOk()).andExpect(jsonPath("$.priceFrom").value(7000));
    }

    @Test void deactivateActivateRoundTripAndTenantIsolation() throws Exception {
        String a = partner(), b = partner();
        UUID id = offer(a);
        mvc.perform(post("/api/v1/partner/services/" + id + "/deactivate").with(BookingApiTest.as(a, "business"))).andExpect(status().isOk()).andExpect(jsonPath("$.active").value(false));
        mvc.perform(get("/api/v1/partner/services").with(BookingApiTest.as(a, "business"))).andExpect(jsonPath("$[0].active").value(false));
        mvc.perform(get("/api/v1/services/" + id).with(BookingApiTest.as("c-" + UUID.randomUUID(), "consumer"))).andExpect(status().isNotFound());
        mvc.perform(post("/api/v1/partner/services/" + id + "/activate").with(BookingApiTest.as(a, "business"))).andExpect(status().isOk()).andExpect(jsonPath("$.active").value(true));
        mvc.perform(post("/api/v1/partner/services/" + id + "/activate").with(BookingApiTest.as(a, "business"))).andExpect(status().isOk());
        mvc.perform(get("/api/v1/services/" + id).with(BookingApiTest.as("c-" + UUID.randomUUID(), "consumer"))).andExpect(status().isOk());
        // Another tenant can neither edit nor activate it, and cannot tell it exists.
        mvc.perform(put("/api/v1/partner/services/" + id).with(BookingApiTest.as(b, "business")).contentType("application/json").content(body(1, "09:00", "13:00", 60)))
                .andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("service_not_found"));
        mvc.perform(post("/api/v1/partner/services/" + id + "/activate").with(BookingApiTest.as(b, "business"))).andExpect(status().isNotFound());
        mvc.perform(put("/api/v1/partner/services/" + UUID.randomUUID()).with(BookingApiTest.as(a, "business")).contentType("application/json").content(body(1, "09:00", "13:00", 60))).andExpect(status().isNotFound());
    }

    @Test void roles() throws Exception {
        UUID any = UUID.randomUUID();
        for (String role : List.of("consumer", "pro", "control")) {
            mvc.perform(put("/api/v1/partner/services/" + any).with(BookingApiTest.as("x-" + role, role)).contentType("application/json").content(body(1, "09:00", "13:00", 60))).andExpect(status().isForbidden());
            mvc.perform(post("/api/v1/partner/services/" + any + "/activate").with(BookingApiTest.as("x-" + role, role))).andExpect(status().isForbidden());
        }
        mvc.perform(put("/api/v1/partner/services/" + any).contentType("application/json").content(body(1, "09:00", "13:00", 60))).andExpect(status().isUnauthorized());
    }
}
