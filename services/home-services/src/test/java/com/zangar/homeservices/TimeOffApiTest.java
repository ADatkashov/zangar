package com.zangar.homeservices;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** Days off of a specialist against real PostgreSQL: no time is offered and no order is assigned inside them. */
@org.springframework.boot.test.context.SpringBootTest
@org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc
class TimeOffApiTest extends IntegrationBase {
    @org.springframework.test.context.DynamicPropertySource
    static void properties(org.springframework.test.context.DynamicPropertyRegistry r) { props(r); }

    @org.springframework.beans.factory.annotation.Autowired org.springframework.test.web.servlet.MockMvc mvc;

    private tools.jackson.databind.JsonNode send(org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder request,
                                                 String subject, String role, String json, int expected) throws Exception {
        var who = "control".equals(role) ? BookingApiTest.control() : BookingApiTest.as(subject, role);
        if (json != null) request.contentType("application/json").content(json);
        String out = mvc.perform(request.with(who)).andExpect(status().is(expected)).andReturn().getResponse().getContentAsString();
        return out.isEmpty() ? null : BookingApiTest.JSON.readTree(out);
    }

    @org.junit.jupiter.api.Test void daysOffAreNotOfferedAndNotAssigned() throws Exception {
        String biz = "biz-" + BookingApiTest.uid(), pro = "pro-" + BookingApiTest.uid(), client = "c-" + BookingApiTest.uid();
        String partner = send(post("/api/v1/control/partners"), "ctl", "control",
                "{\"name\":\"T " + biz + "\",\"memberSubject\":\"" + biz + "\"}", 201).get("id").asString();
        String spec = send(post("/api/v1/control/partners/" + partner + "/specialists"), "ctl", "control",
                "{\"name\":\"М " + pro + "\",\"memberSubject\":\"" + pro + "\"}", 201).get("id").asString();
        String offer = send(post("/api/v1/partner/services"), biz, "business", """
                {"city":"almaty","title":"Электрик","summary":"Электрик на дом","categoryId":"3f1c0001-0000-4000-8000-000000000001","priceFrom":8000,"masterName":"Ерлан",
                 "included":["Диагностика"],"workStart":"09:00","workEnd":"13:00","slotMinutes":60}""", 201).get("id").asString();
        String slot = BookingApiTest.slot(9, 10);
        String day = slot.substring(0, 10);
        var booking = post("/api/v1/booking-requests").header("Idempotency-Key", "k-" + BookingApiTest.uid());
        String id = send(booking, client, "consumer", """
                {"serviceId":"%s","slot":"%s","street":"ул. Абая 10","apartment":"25","note":"x"}""".formatted(offer, slot), 201).get("id").asString();
        send(post("/api/v1/partner/booking-requests/" + id + "/confirm"), biz, "business", null, 200);

        String period = "{\"startsOn\":\"" + day + "\",\"endsOn\":\"" + day + "\"}";
        String mine = send(post("/api/v1/pro/time-off"), pro, "pro", period, 201).get("id").asString();
        assertThat(send(get("/api/v1/pro/time-off"), pro, "pro", null, 200).size()).isEqualTo(1);
        assertThat(send(get("/api/v1/partner/specialists/" + spec + "/time-off"), biz, "business", null, 200).get(0).get("startsOn").asString()).isEqualTo(day);
        String slots = send(get("/api/v1/services/" + offer + "/slots?date=" + day), client, "consumer", null, 200).toString();
        assertThat(slots).doesNotContain("\"available\":true");
        send(post("/api/v1/partner/booking-requests/" + id + "/assign"), biz, "business", "{\"specialistId\":\"" + spec + "\"}", 409);

        send(delete("/api/v1/pro/time-off/" + mine), pro, "pro", null, 204);
        send(delete("/api/v1/pro/time-off/" + mine), pro, "pro", null, 404);
        send(post("/api/v1/partner/booking-requests/" + id + "/assign"), biz, "business", "{\"specialistId\":\"" + spec + "\"}", 200);

        // another company neither reads nor changes them; a wrong period is refused
        String other = "biz-" + BookingApiTest.uid();
        send(post("/api/v1/control/partners"), "ctl", "control", "{\"name\":\"O " + other + "\",\"memberSubject\":\"" + other + "\"}", 201);
        send(get("/api/v1/partner/specialists/" + spec + "/time-off"), other, "business", null, 404);
        send(post("/api/v1/partner/specialists/" + spec + "/time-off"), other, "business", period, 404);
        send(post("/api/v1/pro/time-off"), pro, "pro", "{\"startsOn\":\"" + day + "\",\"endsOn\":\"2020-01-01\"}", 422);
        String theirs = send(post("/api/v1/partner/specialists/" + spec + "/time-off"), biz, "business", period, 201).get("id").asString();
        send(delete("/api/v1/partner/specialists/" + spec + "/time-off/" + theirs), biz, "business", null, 204);
    }
}
