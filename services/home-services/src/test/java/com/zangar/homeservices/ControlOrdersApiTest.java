package com.zangar.homeservices;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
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

    @Test void onlyControlMayList() throws Exception {
        mvc.perform(get("/api/v1/control/booking-requests")).andExpect(status().isUnauthorized());
        for (String role : new String[] {"consumer", "business", "pro"})
            mvc.perform(get("/api/v1/control/booking-requests").with(BookingApiTest.as("x-" + role, role))).andExpect(status().isForbidden());
    }
}
