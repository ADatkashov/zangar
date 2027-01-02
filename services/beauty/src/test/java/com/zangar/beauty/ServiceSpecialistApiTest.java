package com.zangar.beauty;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import org.junit.jupiter.api.Test;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;

class ServiceSpecialistApiTest extends BookingTestBase {
    private Salon salon;
    private String barber;
    private String nails;
    private String manicure;

    private void salonWithNailsOnlyManicure() throws Exception {
        salon = salon("Fade");
        barber = specialist(salon, "Ada");
        nails = specialist(salon, "Bea");
        manicure = service(salon, "Manicure", 5000, 60, 15);
        performers(manicure, "\"" + nails + "\"");
    }

    private void performers(String serviceId, String ids) throws Exception {
        ok(specialistsOf(serviceId, ids));
    }

    private MockHttpServletRequestBuilder specialistsOf(String serviceId, String ids) {
        return put("/api/v1/partner/services/" + serviceId + "/specialists").with(as(salon.biz(), "business"))
                .contentType("application/json").content("{\"specialistIds\":[" + ids + "]}");
    }

    @Test
    void onlyTheListedSpecialistIsOfferedAndBooked() throws Exception {
        salonWithNailsOnlyManicure();

        var masters = ok(get("/api/v1/public/salons/" + salon.id() + "/specialists?serviceIds=" + manicure));
        assertThat(masters.size()).isEqualTo(1);
        assertThat(masters.get(0).get("id").asString()).isEqualTo(nails);
        mvc.perform(booking("client-1", bookingJson(manicure, barber, slot("10:00"))))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("specialist_cannot_perform"));

        book("client-1", manicure, null, slot("10:00"));
        // The barber is free, yet nobody else can do a second manicure at that time.
        mvc.perform(booking("client-2", bookingJson(manicure, null, slot("10:00")))).andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("slot_taken"));
    }

    @Test
    void theSalonCannotAssignOrStrandAVisit() throws Exception {
        salonWithNailsOnlyManicure();
        String id = book("client-1", manicure, null, slot("10:00"));

        mvc.perform(post("/api/v1/partner/appointments/" + id + "/confirm").with(as(salon.biz(), "business"))
                        .contentType("application/json").content("{\"specialistId\":\"" + barber + "\"}"))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("specialist_cannot_perform"));

        // Time off leaves the booking without the only person who can do it.
        mvc.perform(post("/api/v1/partner/specialists/" + nails + "/time-off").with(as(salon.biz(), "business"))
                        .contentType("application/json")
                        .content("{\"startsAt\":\"" + slot("09:00") + "\",\"endsAt\":\"" + slot("12:00") + "\"}"))
                .andExpect(status().isConflict());

        performers(manicure, "\"" + nails + "\",\"" + barber + "\"");
        ok(post("/api/v1/partner/appointments/" + id + "/confirm").with(as(salon.biz(), "business"))
                .contentType("application/json").content("{\"specialistId\":\"" + barber + "\"}"));
    }

    @Test
    void aListThatStrandsABookingIsRefusedAndAForeignSpecialistIsRejected() throws Exception {
        salon = salon("Fade");
        barber = specialist(salon, "Ada");
        nails = specialist(salon, "Bea");
        manicure = service(salon, "Manicure", 5000, 60, 15);
        String cut = service(salon, "Cut", 3000, 60, 15);
        book("client-1", manicure, null, slot("10:00"));
        book("client-2", cut, nails, slot("10:00"));

        mvc.perform(specialistsOf(manicure, "\"" + nails + "\"")).andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("specialists_conflict_bookings"));
        var saved = ok(get("/api/v1/partner/services/" + manicure + "/specialists").with(as(salon.biz(), "business")));
        assertThat(saved.get("specialistIds").size()).isZero();

        mvc.perform(specialistsOf(manicure, "\"00000000-0000-0000-0000-000000000001\""))
                .andExpect(status().isUnprocessableContent()).andExpect(jsonPath("$.code").value("specialist_not_found"));
    }
}
