package com.zangar.homeservices;

import java.util.List;
import java.util.UUID;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import tools.jackson.databind.JsonNode;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** Drives a real order through the API (partner, specialist, offer, booking, confirm, assign, accept, depart, arrive). */
final class JobFlow {
    record Job(String business, String pro, String client, UUID id) {}

    private final MockMvc mvc;

    JobFlow(MockMvc mvc) { this.mvc = mvc; }

    private JsonNode body(MvcResult r) throws Exception { return BookingApiTest.JSON.readTree(r.getResponse().getContentAsString()); }

    Job jobAtArrived(int day) throws Exception {
        IntegrationBase.ensureCity("jobflow-city");
        String uid = BookingApiTest.uid();
        String biz = "biz-" + uid, pro = "pro-" + uid, client = "c-" + uid;
        UUID partner = UUID.fromString(body(mvc.perform(post("/api/v1/control/partners").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"name\":\"F " + biz + "\",\"memberSubject\":\"" + biz + "\"}")).andExpect(status().isCreated()).andReturn()).get("id").asString());
        UUID spec = UUID.fromString(body(mvc.perform(post("/api/v1/control/partners/" + partner + "/specialists").with(BookingApiTest.control())
                .contentType("application/json").content("{\"name\":\"М " + pro + "\",\"memberSubject\":\"" + pro + "\"}"))
                .andExpect(status().isCreated()).andReturn()).get("id").asString());
        UUID offer = UUID.fromString(body(mvc.perform(post("/api/v1/partner/services").with(BookingApiTest.as(biz, "business")).contentType("application/json")
                .content("""
                        {"city":"jobflow-city","title":"Электрик","summary":"Электрик на дом","categoryId":"3f1c0001-0000-4000-8000-000000000001","priceFrom":8000,"masterName":"Ерлан",
                         "included":["Диагностика"],"workStart":"09:00","workEnd":"13:00","slotMinutes":60}"""))
                .andExpect(status().isCreated()).andReturn()).get("id").asString());
        UUID id = UUID.fromString(body(mvc.perform(post("/api/v1/booking-requests").with(BookingApiTest.as(client, "consumer")).header("Idempotency-Key", "k-" + uid)
                .contentType("application/json").content("""
                        {"serviceId":"%s","slot":"%s","street":"ул. Абая 10","apartment":"25","note":"x","latitude":43.24,"longitude":76.89}""".formatted(offer, BookingApiTest.slot(day, 10))))
                .andExpect(status().isCreated()).andReturn()).get("id").asString());
        mvc.perform(post("/api/v1/partner/booking-requests/" + id + "/confirm").with(BookingApiTest.as(biz, "business"))).andExpect(status().isOk());
        mvc.perform(post("/api/v1/partner/booking-requests/" + id + "/assign").with(BookingApiTest.as(biz, "business")).contentType("application/json")
                .content("{\"specialistId\":\"" + spec + "\"}")).andExpect(status().isOk());
        for (String a : List.of("accept", "depart", "arrive")) mvc.perform(post("/api/v1/pro/jobs/" + id + "/" + a).with(BookingApiTest.as(pro, "pro"))).andExpect(status().isOk());
        return new Job(biz, pro, client, id);
    }

    void finish(Job j) throws Exception {
        mvc.perform(post("/api/v1/pro/jobs/" + j.id() + "/start").with(BookingApiTest.as(j.pro(), "pro"))).andExpect(status().isOk());
        agreePrice(mvc, j.pro(), j.client(), j.id());
        mvc.perform(post("/api/v1/pro/jobs/" + j.id() + "/complete").with(BookingApiTest.as(j.pro(), "pro"))).andExpect(status().isOk());
    }

    /** What a completion needs on an order without a fixed price: the specialist's final amount, approved by the customer. */
    static void agreePrice(MockMvc mvc, String pro, String client, UUID id) throws Exception {
        JsonNode listed = BookingApiTest.JSON.readTree(mvc.perform(get("/api/v1/pro/jobs/" + id + "/estimates").with(BookingApiTest.as(pro, "pro")))
                .andExpect(status().isOk()).andReturn().getResponse().getContentAsString());
        for (JsonNode e : listed) {
            if ("estimate".equals(e.get("kind").asString()) && "approved".equals(e.get("status").asString())) return;
        }
        String eid = BookingApiTest.JSON.readTree(mvc.perform(post("/api/v1/pro/jobs/" + id + "/estimates").with(BookingApiTest.as(pro, "pro"))
                        .contentType("application/json").content("{\"kind\":\"estimate\",\"title\":\"Работа\",\"amountTenge\":8000}"))
                .andExpect(status().isCreated()).andReturn().getResponse().getContentAsString()).get("id").asString();
        mvc.perform(post("/api/v1/booking-requests/" + id + "/estimates/" + eid + "/approve").with(BookingApiTest.as(client, "consumer")))
                .andExpect(status().isOk());
    }
}
