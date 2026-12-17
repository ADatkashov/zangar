package com.zangar.homeservices;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;

/** Control sees every order across partners (no customer identity) and can narrow by status; nobody else can. */
@SpringBootTest
@AutoConfigureMockMvc
class ControlOrdersApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;

    @Test void controlListsOrdersAcrossPartnersAndFiltersByStatus() throws Exception {
        JobFlow flow = new JobFlow(mvc);
        JobFlow.Job a = flow.jobAtArrived(7);
        JobFlow.Job b = flow.jobAtArrived(8);
        mvc.perform(get("/api/v1/control/booking-requests").with(BookingApiTest.control())).andExpect(status().isOk())
                .andExpect(jsonPath("$[?(@.id=='" + a.id() + "')].status").value("arrived"))
                .andExpect(jsonPath("$[?(@.id=='" + b.id() + "')]").isNotEmpty())
                .andExpect(jsonPath("$[0].partnerName").isNotEmpty())
                .andExpect(jsonPath("$[0].consumerSubject").doesNotExist())
                .andExpect(jsonPath("$[?(@.id=='" + a.id() + "')].latitude").value(org.hamcrest.Matchers.hasItem(43.24)))
                .andExpect(jsonPath("$[?(@.id=='" + a.id() + "')].longitude").value(org.hamcrest.Matchers.hasItem(76.89)))
                .andExpect(jsonPath("$[?(@.id=='" + a.id() + "')].orderNumber").value(org.hamcrest.Matchers.hasItem(org.hamcrest.Matchers.startsWith("Z-"))))
                .andExpect(jsonPath("$[?(@.id=='" + a.id() + "')].priceType").exists())
                .andExpect(jsonPath("$[?(@.id=='" + a.id() + "')].slotMinutes").exists());
        flow.finish(a);
        mvc.perform(get("/api/v1/control/booking-requests?status=completed").with(BookingApiTest.control())).andExpect(status().isOk())
                .andExpect(jsonPath("$[?(@.id=='" + a.id() + "')]").isNotEmpty())
                .andExpect(jsonPath("$[?(@.id=='" + b.id() + "')]").isEmpty());
        mvc.perform(get("/api/v1/control/booking-requests?status=bogus").with(BookingApiTest.control())).andExpect(status().isUnprocessableEntity());
    }

    @Test void specialistFilterCombinesWithStatusAndRequiresControl() throws Exception {
        JobFlow flow = new JobFlow(mvc);
        JobFlow.Job a = flow.jobAtArrived(7);
        flow.jobAtArrived(8);
        String path = "/api/v1/control/booking-requests";
        var response = mvc.perform(get(path).with(BookingApiTest.control())).andExpect(status().isOk()).andReturn();
        var rows = BookingApiTest.JSON.readTree(response.getResponse().getContentAsString());
        String specialist = rows.valueStream().filter(row -> row.get("id").asString().equals(a.id().toString()))
                .findFirst().orElseThrow().get("specialistId").asString();
        mvc.perform(get(path).param("specialistId", specialist).with(BookingApiTest.control()))
                .andExpect(status().isOk()).andExpect(jsonPath("$.length()").value(1))
                .andExpect(jsonPath("$[0].id").value(a.id().toString()));
        mvc.perform(get(path).param("specialistId", specialist).param("status", "completed").with(BookingApiTest.control()))
                .andExpect(status().isOk()).andExpect(jsonPath("$").isEmpty());
        mvc.perform(get(path).param("specialistId", specialist).with(BookingApiTest.as(a.pro(), "pro")))
                .andExpect(status().isForbidden());
    }

    @Test void orderHistoryIsScopedAndPaged(@Autowired org.springframework.jdbc.core.simple.JdbcClient jdbc) throws Exception {
        JobFlow flow = new JobFlow(mvc);
        var a = flow.jobAtArrived(15);
        flow.jobAtArrived(16);
        String path = "/api/v1/control/order-history";
        String partner = jdbc.sql("SELECT partner_id::text FROM booking_request WHERE id = :id").param("id", a.id()).query(String.class).single();
        String specialist = jdbc.sql("SELECT specialist_id::text FROM booking_request WHERE id = :id").param("id", a.id()).query(String.class).single();
        String number = jdbc.sql("SELECT order_number FROM booking_request WHERE id = :id").param("id", a.id()).query(String.class).single();
        mvc.perform(get(path).param("partnerId", partner)).andExpect(status().isUnauthorized());
        for (String role : new String[]{"consumer", "business", "pro"}) {
            mvc.perform(get(path).param("partnerId", partner).with(BookingApiTest.as("other", role))).andExpect(status().isForbidden());
        }
        mvc.perform(get(path).with(BookingApiTest.control())).andExpect(status().is(422));
        mvc.perform(get(path).param("partnerId", partner).param("specialistId", specialist).with(BookingApiTest.control())).andExpect(status().is(422));
        mvc.perform(get(path).param("partnerId", partner).param("limit", "101").with(BookingApiTest.control())).andExpect(status().is(422));
        for (String filter : new String[]{"partnerId=" + partner, "specialistId=" + specialist}) {
            mvc.perform(get(path + "?" + filter).param("limit", "1").with(BookingApiTest.control()))
                    .andExpect(status().isOk()).andExpect(jsonPath("$.items.length()").value(1))
                    .andExpect(jsonPath("$.items[0].id").value(a.id().toString())).andExpect(jsonPath("$.more").value(false))
                    .andExpect(jsonPath("$.items[0].consumerSubject").doesNotExist());
            mvc.perform(get(path + "?" + filter).param("q", number.toLowerCase(java.util.Locale.ROOT)).with(BookingApiTest.control()))
                    .andExpect(status().isOk()).andExpect(jsonPath("$.items.length()").value(1));
            for (String key : new String[]{"offset", "q", "status"}) {
                String value = key.equals("offset") ? "1" : key.equals("q") ? "%_" : "completed";
                mvc.perform(get(path + "?" + filter).param(key, value).with(BookingApiTest.control()))
                        .andExpect(status().isOk()).andExpect(jsonPath("$.items").isEmpty());
            }
        }
    }

    @Test void controlReadsEstimatesAndOthersMayNot() throws Exception {
        JobFlow flow = new JobFlow(mvc);
        JobFlow.Job j = flow.jobAtArrived(9);
        mvc.perform(post("/api/v1/pro/jobs/" + j.id() + "/start").with(BookingApiTest.as(j.pro(), "pro"))).andExpect(status().isOk());
        mvc.perform(post("/api/v1/pro/jobs/" + j.id() + "/estimates").with(BookingApiTest.as(j.pro(), "pro")).contentType("application/json")
                .content("{\"kind\":\"estimate\",\"title\":\"Смеситель и работа\",\"amountTenge\":15000}")).andExpect(status().isCreated());
        mvc.perform(get("/api/v1/control/booking-requests/" + j.id() + "/estimates").with(BookingApiTest.control())).andExpect(status().isOk())
                .andExpect(jsonPath("$[0].title").value("Смеситель и работа"))
                .andExpect(jsonPath("$[0].amountTenge").value(15000))
                .andExpect(jsonPath("$[0].status").value("proposed"));
        mvc.perform(get("/api/v1/control/booking-requests/" + j.id() + "/estimates").with(BookingApiTest.as(j.client(), "consumer"))).andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/control/booking-requests/" + java.util.UUID.randomUUID() + "/estimates").with(BookingApiTest.control())).andExpect(status().isNotFound());
    }

    @Test void onlyControlMayList() throws Exception {
        mvc.perform(get("/api/v1/control/booking-requests")).andExpect(status().isUnauthorized());
        for (String role : new String[] {"consumer", "business", "pro"})
            mvc.perform(get("/api/v1/control/booking-requests").with(BookingApiTest.as("x-" + role, role))).andExpect(status().isForbidden());
    }
}
