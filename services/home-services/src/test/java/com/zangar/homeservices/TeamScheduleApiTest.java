package com.zangar.homeservices;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.time.LocalDate;
import java.time.ZoneId;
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
import tools.jackson.databind.ObjectMapper;

/** The partner manages its own team (add, rename, shift, employment) and its work schedule; both are enforced by the server. */
@SpringBootTest
@AutoConfigureMockMvc
class TeamScheduleApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    static final ObjectMapper JSON = new ObjectMapper();

    private JsonNode json(MvcResult r) throws Exception { return JSON.readTree(r.getResponse().getContentAsString()); }

    @Test void partnerAddsRenamesSwitchesShiftAndDeactivatesOnlyWithoutLiveJobs() throws Exception {
        JobFlow.Job j = new JobFlow(mvc).jobAtArrived(9);
        String biz = j.business();
        JsonNode created = json(mvc.perform(post("/api/v1/partner/specialists").with(BookingApiTest.as(biz, "business")).contentType("application/json")
                .content("{\"name\":\"Новый мастер\"}")).andExpect(status().isCreated()).andExpect(jsonPath("$.available").value(true))
                .andExpect(jsonPath("$.linked").value(false)).andReturn());
        String id = created.get("id").asString();
        mvc.perform(put("/api/v1/partner/specialists/" + id).with(BookingApiTest.as(biz, "business")).contentType("application/json")
                .content("{\"name\":\"Мастер Б\",\"active\":true,\"available\":false}")).andExpect(status().isOk())
                .andExpect(jsonPath("$.name").value("Мастер Б")).andExpect(jsonPath("$.available").value(false));
        mvc.perform(get("/api/v1/partner/specialists").with(BookingApiTest.as(biz, "business")))
                .andExpect(jsonPath("$[?(@.id=='" + id + "')].available").value(false));
        // an unavailable specialist cannot be assigned
        mvc.perform(post("/api/v1/partner/booking-requests/" + j.id() + "/assign").with(BookingApiTest.as(biz, "business")).contentType("application/json")
                .content("{\"specialistId\":\"" + id + "\"}")).andExpect(status().isNotFound());
        // another partner cannot touch this specialist
        JobFlow.Job other = new JobFlow(mvc).jobAtArrived(10);
        mvc.perform(put("/api/v1/partner/specialists/" + id).with(BookingApiTest.as(other.business(), "business")).contentType("application/json")
                .content("{\"name\":\"x\",\"active\":false,\"available\":false}")).andExpect(status().isNotFound());
        // the specialist with a live job cannot be deactivated; the idle one can
        String live = json(mvc.perform(get("/api/v1/partner/specialists").with(BookingApiTest.as(biz, "business"))).andReturn()).get(0).get("id").asString();
        mvc.perform(put("/api/v1/partner/specialists/" + live).with(BookingApiTest.as(biz, "business")).contentType("application/json")
                .content("{\"name\":\"М\",\"active\":false,\"available\":true}")).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("has_live_jobs"));
        mvc.perform(put("/api/v1/partner/specialists/" + id).with(BookingApiTest.as(biz, "business")).contentType("application/json")
                .content("{\"name\":\"Мастер Б\",\"active\":false,\"available\":false}")).andExpect(status().isOk()).andExpect(jsonPath("$.active").value(false));
        mvc.perform(post("/api/v1/partner/specialists").with(BookingApiTest.as(biz, "business")).contentType("application/json").content("{\"name\":\"\"}"))
                .andExpect(status().isBadRequest());
    }

    @Test void controlLinksTheExistingBusinessSpecialistWithoutReplacingItsAccount() throws Exception {
        String business = "business-" + UUID.randomUUID();
        String pro = "pro-" + UUID.randomUUID();
        var control = BookingApiTest.as("control-user", "control");
        String partners = "/api/v1/control/partners";
        String partnerId = json(mvc.perform(post(partners).with(control).contentType("application/json")
                .content(JSON.writeValueAsString(java.util.Map.of("name", "Test partner", "memberSubject", business))))
                .andExpect(status().isCreated()).andReturn()).get("id").asString();
        String specialistId = json(mvc.perform(post("/api/v1/partner/specialists")
                .with(BookingApiTest.as(business, "business")).contentType("application/json")
                .content("{\"name\":\"Test specialist\"}")).andExpect(status().isCreated()).andReturn()).get("id").asString();
        String team = partners + "/" + partnerId + "/specialists";
        String account = team + "/" + specialistId + "/account";
        String input = JSON.writeValueAsString(java.util.Map.of("memberSubject", pro));

        mvc.perform(get(partners).with(control)).andExpect(status().isOk())
                .andExpect(jsonPath("$[?(@.id=='" + partnerId + "')].name").value("Test partner"));
        mvc.perform(get(team).with(control)).andExpect(status().isOk())
                .andExpect(jsonPath("$[0].linked").value(false))
                .andExpect(jsonPath("$[0].subject").doesNotExist());
        mvc.perform(put(account).with(BookingApiTest.as(business, "business")).contentType("application/json").content(input))
                .andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/pro/jobs").with(BookingApiTest.as(pro, "pro"))).andExpect(status().isForbidden());
        for (int attempt = 0; attempt < 2; attempt++) {
            mvc.perform(put(account).with(control).contentType("application/json").content(input))
                    .andExpect(status().isOk()).andExpect(jsonPath("$.id").value(specialistId))
                    .andExpect(jsonPath("$.linked").value(true));
        }
        mvc.perform(put(account).with(control).contentType("application/json").content("{\"memberSubject\":\"different-pro\"}"))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("specialist_already_linked"));
        mvc.perform(get("/api/v1/pro/jobs").with(BookingApiTest.as(pro, "pro"))).andExpect(status().isOk());
        mvc.perform(get("/api/v1/partner/specialists").with(BookingApiTest.as(business, "business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.length()").value(1))
                .andExpect(jsonPath("$[0].id").value(specialistId)).andExpect(jsonPath("$[0].linked").value(true));
    }

    @Test void scheduleNarrowsSlotsAndBookingsToWorkingDays() throws Exception {
        JobFlow.Job j = new JobFlow(mvc).jobAtArrived(11); // creates a partner with an offer 09:00-13:00
        String biz = j.business();
        UUID offer = UUID.fromString(json(mvc.perform(get("/api/v1/partner/services").with(BookingApiTest.as(biz, "business"))).andReturn()).get(0).get("id").asString());
        LocalDate day = LocalDate.now(ZoneId.of("Asia/Almaty")).plusDays(15);
        int wd = day.getDayOfWeek().getValue(), otherWd = wd % 7 + 1;
        mvc.perform(get("/api/v1/partner/schedule").with(BookingApiTest.as(biz, "business"))).andExpect(jsonPath("$.days.length()").value(0));
        mvc.perform(get("/api/v1/services/" + offer + "/slots?date=" + day).with(BookingApiTest.as("c-1", "consumer"))).andExpect(jsonPath("$.length()").value(4));
        // only the other weekday is a working day: this day has no slots and cannot be booked
        mvc.perform(put("/api/v1/partner/schedule").with(BookingApiTest.as(biz, "business")).contentType("application/json")
                .content("{\"days\":[{\"weekday\":" + otherWd + ",\"start\":\"09:00\",\"end\":\"13:00\"}]}")).andExpect(status().isOk())
                .andExpect(jsonPath("$.days[0].weekday").value(otherWd));
        mvc.perform(get("/api/v1/services/" + offer + "/slots?date=" + day).with(BookingApiTest.as("c-1", "consumer"))).andExpect(jsonPath("$.length()").value(0));
        mvc.perform(post("/api/v1/booking-requests").with(BookingApiTest.as("c-1", "consumer")).header("Idempotency-Key", "k-" + UUID.randomUUID()).contentType("application/json")
                .content("{\"serviceId\":\"" + offer + "\",\"slot\":\"" + BookingApiTest.slot(15, 10) + "\",\"street\":\"Абая 10\",\"apartment\":\"1\"}"))
                .andExpect(status().isUnprocessableEntity()).andExpect(jsonPath("$.code").value("invalid_slot"));
        // a working day with shorter hours trims the grid (10:00-12:00 of 09:00-13:00 hours, 60 min slots = 2 slots)
        mvc.perform(put("/api/v1/partner/schedule").with(BookingApiTest.as(biz, "business")).contentType("application/json")
                .content("{\"days\":[{\"weekday\":" + wd + ",\"start\":\"10:00\",\"end\":\"12:00\"}]}")).andExpect(status().isOk());
        mvc.perform(get("/api/v1/services/" + offer + "/slots?date=" + day).with(BookingApiTest.as("c-1", "consumer"))).andExpect(jsonPath("$.length()").value(2));
        // validation, and an empty list clears the schedule
        mvc.perform(put("/api/v1/partner/schedule").with(BookingApiTest.as(biz, "business")).contentType("application/json")
                .content("{\"days\":[{\"weekday\":1,\"start\":\"12:00\",\"end\":\"10:00\"}]}")).andExpect(status().isUnprocessableEntity());
        mvc.perform(put("/api/v1/partner/schedule").with(BookingApiTest.as(biz, "business")).contentType("application/json")
                .content("{\"days\":[{\"weekday\":1,\"start\":\"09:00\",\"end\":\"10:00\"},{\"weekday\":1,\"start\":\"11:00\",\"end\":\"12:00\"}]}")).andExpect(status().isUnprocessableEntity());
        mvc.perform(put("/api/v1/partner/schedule").with(BookingApiTest.as(biz, "business")).contentType("application/json")
                .content("{\"days\":[{\"weekday\":9,\"start\":\"09:00\",\"end\":\"10:00\"}]}")).andExpect(status().isBadRequest());
        mvc.perform(put("/api/v1/partner/schedule").with(BookingApiTest.as(biz, "business")).contentType("application/json").content("{\"days\":[]}")).andExpect(status().isOk());
        mvc.perform(get("/api/v1/services/" + offer + "/slots?date=" + day).with(BookingApiTest.as("c-1", "consumer"))).andExpect(jsonPath("$.length()").value(4));
    }

    @Test void rolesAndAuthentication() throws Exception {
        for (String role : new String[] {"consumer", "pro", "control"}) {
            mvc.perform(get("/api/v1/partner/schedule").with(BookingApiTest.as("x-" + role, role))).andExpect(status().isForbidden());
            mvc.perform(post("/api/v1/partner/specialists").with(BookingApiTest.as("x-" + role, role)).contentType("application/json").content("{\"name\":\"a\"}")).andExpect(status().isForbidden());
        }
        mvc.perform(get("/api/v1/partner/schedule")).andExpect(status().isUnauthorized());
        mvc.perform(get("/api/v1/partner/schedule").with(BookingApiTest.as("unlinked-biz", "business"))).andExpect(status().isForbidden());
    }
}
