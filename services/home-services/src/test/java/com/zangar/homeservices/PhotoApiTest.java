package com.zangar.homeservices;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.zangar.homeservices.booking.PhotoStorage;
import java.time.Instant;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Bean;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import tools.jackson.databind.JsonNode;

/** Photo evidence with an in-memory storage double (a real provider is not approved). Metadata, roles, tenant and the honest "not uploaded" rule. */
@SpringBootTest
@AutoConfigureMockMvc
class PhotoApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); r.add("zangar.photos.provider", () -> "fake"); }

    /** In-memory stand-in: `put` simulates the client's HTTP PUT reaching storage. */
    static final Set<String> STORED = ConcurrentHashMap.newKeySet();
    static final Set<String> DELETED = ConcurrentHashMap.newKeySet();

    @TestConfiguration
    static class Fake {
        @Bean PhotoStorage fakeStorage() {
            return new PhotoStorage() {
                @Override public UploadTarget prepareUpload(String key, String contentType, long sizeBytes) {
                    return new UploadTarget("https://storage.test/" + key, Instant.parse("2030-01-01T00:00:00Z"));
                }
                @Override public UploadTarget viewUrl(String key) {
                    return new UploadTarget("https://storage.test/view/" + key, Instant.parse("2030-01-01T00:00:00Z"));
                }
                @Override public void deleteImage(String key) { STORED.remove(key); DELETED.add(key); }
                @Override public boolean exists(String key, long sizeBytes) { return STORED.contains(key); }
            };
        }
    }

    @Autowired MockMvc mvc;

    private JsonNode body(MvcResult r) throws Exception { return BookingApiTest.JSON.readTree(r.getResponse().getContentAsString()); }

    private MvcResult request(JobFlow.Job j, String json, int expected) throws Exception {
        return mvc.perform(post("/api/v1/pro/jobs/" + j.id() + "/photos").with(BookingApiTest.as(j.pro(), "pro")).contentType("application/json").content(json))
                .andExpect(status().is(expected)).andReturn();
    }

    private static final String PHOTO = "{\"kind\":\"before\",\"contentType\":\"image/jpeg\",\"sizeBytes\":123456}";

    @Test void photoIsUploadedOnlyAfterStorageConfirmsAndThenVisibleToConsumerAndPartner() throws Exception {
        JobFlow.Job j = new JobFlow(mvc).jobAtArrived(20);
        JsonNode up = body(request(j, PHOTO, 201));
        UUID pid = UUID.fromString(up.get("photo").get("id").asString());
        assertThat(up.get("uploadUrl").asString()).startsWith("https://storage.test/bookings/" + j.id() + "/" + pid);
        assertThat(up.get("photo").get("status").asString()).isEqualTo("requested");
        // not stored yet: confirm is refused and the photo stays hidden from the consumer and the partner
        mvc.perform(post("/api/v1/pro/jobs/" + j.id() + "/photos/" + pid + "/confirm").with(BookingApiTest.as(j.pro(), "pro")))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("not_uploaded"));
        mvc.perform(get("/api/v1/booking-requests/" + j.id() + "/photos").with(BookingApiTest.as(j.client(), "consumer")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.length()").value(0));
        STORED.add("bookings/" + j.id() + "/" + pid);
        mvc.perform(post("/api/v1/pro/jobs/" + j.id() + "/photos/" + pid + "/confirm").with(BookingApiTest.as(j.pro(), "pro")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("uploaded"));
        mvc.perform(post("/api/v1/pro/jobs/" + j.id() + "/photos/" + pid + "/confirm").with(BookingApiTest.as(j.pro(), "pro"))).andExpect(status().isOk()); // idempotent
        mvc.perform(get("/api/v1/booking-requests/" + j.id() + "/photos").with(BookingApiTest.as(j.client(), "consumer")))
                .andExpect(jsonPath("$.length()").value(1)).andExpect(jsonPath("$[0].uploadUrl").doesNotExist());
        mvc.perform(get("/api/v1/partner/booking-requests/" + j.id() + "/photos").with(BookingApiTest.as(j.business(), "business")))
                .andExpect(jsonPath("$.length()").value(1));
        mvc.perform(get("/api/v1/control/booking-requests/" + j.id() + "/events").with(BookingApiTest.control()))
                .andExpect(jsonPath("$[?(@.action=='photo_requested')]").isNotEmpty()).andExpect(jsonPath("$[?(@.action=='photo_uploaded')]").isNotEmpty());
    }

    @Test void viewUrlOnlyForUploadedPhotosOfOwnBookingAndRole() throws Exception {
        JobFlow flow = new JobFlow(mvc);
        JobFlow.Job a = flow.jobAtArrived(26), b = flow.jobAtArrived(27);
        UUID pid = UUID.fromString(body(request(a, PHOTO, 201)).get("photo").get("id").asString());
        String viewPro = "/api/v1/pro/jobs/" + a.id() + "/photos/" + pid + "/view";
        String viewClient = "/api/v1/booking-requests/" + a.id() + "/photos/" + pid + "/view";
        String viewPartner = "/api/v1/partner/booking-requests/" + a.id() + "/photos/" + pid + "/view";
        mvc.perform(get(viewClient).with(BookingApiTest.as(a.client(), "consumer"))).andExpect(status().isNotFound()); // requested, not uploaded
        STORED.add("bookings/" + a.id() + "/" + pid);
        mvc.perform(post("/api/v1/pro/jobs/" + a.id() + "/photos/" + pid + "/confirm").with(BookingApiTest.as(a.pro(), "pro"))).andExpect(status().isOk());
        mvc.perform(get(viewClient).with(BookingApiTest.as(a.client(), "consumer"))).andExpect(status().isOk())
                .andExpect(jsonPath("$.url").value("https://storage.test/view/bookings/" + a.id() + "/" + pid)).andExpect(jsonPath("$.expiresAt").exists());
        mvc.perform(get(viewPartner).with(BookingApiTest.as(a.business(), "business"))).andExpect(status().isOk());
        mvc.perform(get(viewPro).with(BookingApiTest.as(a.pro(), "pro"))).andExpect(status().isOk());
        // Control reviews evidence of any order (dispute handling); nobody else may use the control paths.
        mvc.perform(get("/api/v1/control/booking-requests/" + a.id() + "/photos").with(BookingApiTest.control())).andExpect(status().isOk()).andExpect(jsonPath("$.length()").value(1));
        mvc.perform(get("/api/v1/control/booking-requests/" + a.id() + "/photos/" + pid + "/view").with(BookingApiTest.control())).andExpect(status().isOk())
                .andExpect(jsonPath("$.url").value("https://storage.test/view/bookings/" + a.id() + "/" + pid));
        mvc.perform(get("/api/v1/control/booking-requests/" + b.id() + "/photos/" + pid + "/view").with(BookingApiTest.control())).andExpect(status().isNotFound());
        mvc.perform(get("/api/v1/control/booking-requests/" + a.id() + "/photos").with(BookingApiTest.as(a.business(), "business"))).andExpect(status().isForbidden());
        // another customer, partner, specialist, wrong role, anonymous, photo id of a different booking
        mvc.perform(get(viewClient).with(BookingApiTest.as(b.client(), "consumer"))).andExpect(status().isNotFound());
        mvc.perform(get(viewPartner).with(BookingApiTest.as(b.business(), "business"))).andExpect(status().isNotFound());
        mvc.perform(get(viewPro).with(BookingApiTest.as(b.pro(), "pro"))).andExpect(status().isNotFound());
        mvc.perform(get(viewClient).with(BookingApiTest.as(a.pro(), "pro"))).andExpect(status().isForbidden());
        mvc.perform(get(viewClient)).andExpect(status().isUnauthorized());
        mvc.perform(get("/api/v1/booking-requests/" + b.id() + "/photos/" + pid + "/view").with(BookingApiTest.as(b.client(), "consumer"))).andExpect(status().isNotFound());
    }

    @Test void unconfirmedReservationExpiresAfter24HoursAndNoLongerCountsOrConfirms() throws Exception {
        JobFlow.Job j = new JobFlow(mvc).jobAtArrived(28);
        for (int i = 0; i < 20; i++) request(j, PHOTO, 201);
        request(j, PHOTO, 409);                                   // limit reached
        try (var c = java.sql.DriverManager.getConnection(dbUrl(), dbUser(), dbPassword());
             var st = c.prepareStatement("UPDATE booking_photo SET created_at = current_timestamp - interval '25 hours' WHERE booking_id = ?")) {
            st.setObject(1, j.id());
            assertThat(st.executeUpdate()).isEqualTo(20);
        }
        mvc.perform(get("/api/v1/pro/jobs/" + j.id() + "/photos").with(BookingApiTest.as(j.pro(), "pro"))).andExpect(jsonPath("$.length()").value(0));
        UUID fresh = UUID.fromString(body(request(j, PHOTO, 201)).get("photo").get("id").asString());   // slots are free again
        STORED.add("bookings/" + j.id() + "/" + fresh);
        mvc.perform(post("/api/v1/pro/jobs/" + j.id() + "/photos/" + fresh + "/confirm").with(BookingApiTest.as(j.pro(), "pro"))).andExpect(status().isOk());
    }

    @Test void expiredReservationCannotBeConfirmed() throws Exception {
        JobFlow.Job j = new JobFlow(mvc).jobAtArrived(29);
        UUID pid = UUID.fromString(body(request(j, PHOTO, 201)).get("photo").get("id").asString());
        STORED.add("bookings/" + j.id() + "/" + pid);
        try (var c = java.sql.DriverManager.getConnection(dbUrl(), dbUser(), dbPassword());
             var st = c.prepareStatement("UPDATE booking_photo SET created_at = current_timestamp - interval '25 hours' WHERE id = ?")) {
            st.setObject(1, pid);
            st.executeUpdate();
        }
        mvc.perform(post("/api/v1/pro/jobs/" + j.id() + "/photos/" + pid + "/confirm").with(BookingApiTest.as(j.pro(), "pro")))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("photo_expired"));
    }

    @Test void validationLimitAndStateRules() throws Exception {
        JobFlow.Job j = new JobFlow(mvc).jobAtArrived(21);
        request(j, "{\"kind\":\"before\",\"contentType\":\"image/gif\",\"sizeBytes\":10}", 400);
        request(j, "{\"kind\":\"before\",\"contentType\":\"image/png\",\"sizeBytes\":0}", 400);
        request(j, "{\"kind\":\"before\",\"contentType\":\"image/png\",\"sizeBytes\":10485761}", 400);
        request(j, "{\"kind\":\"selfie\",\"contentType\":\"image/png\",\"sizeBytes\":10}", 400);
        for (int i = 0; i < 20; i++) request(j, PHOTO, 201);
        mvc.perform(post("/api/v1/pro/jobs/" + j.id() + "/photos").with(BookingApiTest.as(j.pro(), "pro")).contentType("application/json").content(PHOTO))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("photo_limit"));
        JobFlow.Job done = new JobFlow(mvc).jobAtArrived(22);
        new JobFlow(mvc).finish(done);
        request(done, PHOTO, 409);                                  // not after completion
    }

    @Test void rolesOwnershipAndTenantIsolation() throws Exception {
        JobFlow flow = new JobFlow(mvc);
        JobFlow.Job a = flow.jobAtArrived(23), b = flow.jobAtArrived(24);
        UUID pid = UUID.fromString(body(request(a, PHOTO, 201)).get("photo").get("id").asString());
        STORED.add("bookings/" + a.id() + "/" + pid);
        mvc.perform(post("/api/v1/pro/jobs/" + a.id() + "/photos").with(BookingApiTest.as(b.pro(), "pro")).contentType("application/json").content(PHOTO)).andExpect(status().isNotFound());
        mvc.perform(post("/api/v1/pro/jobs/" + a.id() + "/photos/" + pid + "/confirm").with(BookingApiTest.as(b.pro(), "pro"))).andExpect(status().isNotFound());
        mvc.perform(post("/api/v1/pro/jobs/" + b.id() + "/photos/" + pid + "/confirm").with(BookingApiTest.as(b.pro(), "pro"))).andExpect(status().isNotFound()); // id confusion
        mvc.perform(get("/api/v1/pro/jobs/" + a.id() + "/photos").with(BookingApiTest.as(b.pro(), "pro"))).andExpect(status().isNotFound());
        mvc.perform(get("/api/v1/booking-requests/" + a.id() + "/photos").with(BookingApiTest.as(b.client(), "consumer"))).andExpect(status().isNotFound());
        mvc.perform(get("/api/v1/partner/booking-requests/" + a.id() + "/photos").with(BookingApiTest.as(b.business(), "business"))).andExpect(status().isNotFound());
        mvc.perform(post("/api/v1/pro/jobs/" + a.id() + "/photos").with(BookingApiTest.as(a.client(), "consumer")).contentType("application/json").content(PHOTO)).andExpect(status().isForbidden());
        mvc.perform(post("/api/v1/pro/jobs/" + a.id() + "/photos").contentType("application/json").content(PHOTO)).andExpect(status().isUnauthorized());
        assertThat(List.of(a.id(), b.id())).doesNotHaveDuplicates();
    }

    @Test void proDeletesOwnPhotoIdempotentlyFreesSlotAndAudits() throws Exception {
        JobFlow flow = new JobFlow(mvc);
        JobFlow.Job a = flow.jobAtArrived(30), b = flow.jobAtArrived(31);
        UUID pid = UUID.fromString(body(request(a, PHOTO, 201)).get("photo").get("id").asString());
        String key = "bookings/" + a.id() + "/" + pid;
        STORED.add(key);
        mvc.perform(post("/api/v1/pro/jobs/" + a.id() + "/photos/" + pid + "/confirm").with(BookingApiTest.as(a.pro(), "pro"))).andExpect(status().isOk());
        String url = "/api/v1/pro/jobs/" + a.id() + "/photos/" + pid;
        // not assigned / wrong role / anonymous: nothing is revealed or removed
        mvc.perform(delete(url).with(BookingApiTest.as(b.pro(), "pro"))).andExpect(status().isNotFound());
        mvc.perform(delete(url).with(BookingApiTest.as(a.client(), "consumer"))).andExpect(status().isForbidden());
        mvc.perform(delete(url)).andExpect(status().isUnauthorized());
        // a photo id of another job does not delete anything on this one
        mvc.perform(delete("/api/v1/pro/jobs/" + b.id() + "/photos/" + pid).with(BookingApiTest.as(b.pro(), "pro"))).andExpect(status().isNoContent());
        assertThat(STORED).contains(key);
        mvc.perform(get("/api/v1/pro/jobs/" + a.id() + "/photos").with(BookingApiTest.as(a.pro(), "pro"))).andExpect(jsonPath("$.length()").value(1));
        // owner deletes: row and object are gone, second delete is still 204
        mvc.perform(delete(url).with(BookingApiTest.as(a.pro(), "pro"))).andExpect(status().isNoContent());
        assertThat(DELETED).contains(key);
        assertThat(STORED).doesNotContain(key);
        mvc.perform(delete(url).with(BookingApiTest.as(a.pro(), "pro"))).andExpect(status().isNoContent());
        mvc.perform(get("/api/v1/pro/jobs/" + a.id() + "/photos").with(BookingApiTest.as(a.pro(), "pro"))).andExpect(jsonPath("$.length()").value(0));
        mvc.perform(get("/api/v1/pro/jobs/" + a.id() + "/photos/" + pid + "/view").with(BookingApiTest.as(a.pro(), "pro"))).andExpect(status().isNotFound());
        mvc.perform(get("/api/v1/control/booking-requests/" + a.id() + "/events").with(BookingApiTest.control()))
                .andExpect(jsonPath("$[?(@.action=='photo_deleted')]").isNotEmpty());
        // the 20-photo cap counts again after deletes
        UUID first = null;
        for (int i = 0; i < 20; i++) {
            UUID id = UUID.fromString(body(request(a, PHOTO, 201)).get("photo").get("id").asString());
            if (first == null) first = id;
        }
        request(a, PHOTO, 409);
        mvc.perform(delete("/api/v1/pro/jobs/" + a.id() + "/photos/" + first).with(BookingApiTest.as(a.pro(), "pro"))).andExpect(status().isNoContent());
        request(a, PHOTO, 201);
    }

    @Test void deleteIsRefusedAfterCompletion() throws Exception {
        JobFlow flow = new JobFlow(mvc);
        JobFlow.Job j = flow.jobAtArrived(32);
        UUID pid = UUID.fromString(body(request(j, PHOTO, 201)).get("photo").get("id").asString());
        flow.finish(j);
        mvc.perform(delete("/api/v1/pro/jobs/" + j.id() + "/photos/" + pid).with(BookingApiTest.as(j.pro(), "pro")))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("invalid_state"));
    }
}
