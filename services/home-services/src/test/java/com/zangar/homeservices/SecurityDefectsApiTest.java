package com.zangar.homeservices;

import com.zangar.homeservices.catalog.application.ImageUploads.ImageSpec;
import com.zangar.homeservices.catalog.application.PartnerContent.Content;
import com.zangar.homeservices.catalog.application.PartnerContent.Profile;
import com.zangar.homeservices.catalog.application.business.PartnerContentService;
import com.zangar.homeservices.media.domain.PhotoStorage;
import com.zangar.homeservices.web.ApiException;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.assertj.core.api.ThrowableAssert.ThrowingCallable;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Bean;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.transaction.annotation.Transactional;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** Regressions for authorization and audit defects: partner content, problem photos, invitation revoke, Control audit. */
@SpringBootTest
@AutoConfigureMockMvc
class SecurityDefectsApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); r.add("zangar.photos.provider", () -> "fake"); }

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
                @Override public boolean exists(String key, long sizeBytes) { return true; }
                @Override public boolean confirmUpload(String key, String contentType, long sizeBytes) { return true; }
            };
        }
    }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;
    @Autowired PartnerContentService content;

    private void member(String subject, UUID partner, String role) {
        jdbc.sql("INSERT INTO partner_member(subject, partner_id, role) VALUES (:s, :p, :r)")
                .param("s", subject).param("p", partner).param("r", role).update();
    }

    private UUID partnerOf(JobFlow.Job job) {
        return jdbc.sql("SELECT partner_id FROM partner_member WHERE subject = :s").param("s", job.business()).query(UUID.class).single();
    }

    private UUID bookingValue(JobFlow.Job job, String column) {
        return jdbc.sql("SELECT " + column + " FROM booking_request WHERE id = :i").param("i", job.id()).query(UUID.class).single();
    }

    private static void denied(ThrowingCallable call) {
        assertThatThrownBy(call).isInstanceOfSatisfying(ApiException.class,
                e -> assertThat(e.code()).isEqualTo("insufficient_role"));
    }

    @Test
    @Transactional
    void viewersAndStaffCannotWriteServiceContent() throws Exception {
        JobFlow.Job job = new JobFlow(mvc).jobAtArrived(41);
        UUID partner = partnerOf(job);
        UUID offer = bookingValue(job, "offer_id");
        UUID specialist = bookingValue(job, "specialist_id");
        String u = BookingApiTest.uid();
        member("cv-" + u, partner, "VIEWER");
        member("cs-" + u, partner, "STAFF");
        member("cm-" + u, partner, "MANAGER");
        ImageSpec spec = new ImageSpec("image/png", 10, "abcdef012345");
        Content texts = new Content(null, null, null, null, "from", null, List.of());
        Profile profile = new Profile("Мастер", null, null, 3);
        for (String who : new String[] {"cv-" + u, "cs-" + u}) {
            denied(() -> content.coverUpload(who, offer, spec));
            denied(() -> content.confirmCover(who, offer, spec));
            denied(() -> content.galleryUpload(who, offer, spec));
            denied(() -> content.confirmImage(who, offer, spec));
            denied(() -> content.hideImage(who, offer, UUID.randomUUID()));
            denied(() -> content.setContent(who, offer, texts));
            denied(() -> content.link(who, offer, specialist));
            denied(() -> content.unlink(who, offer, specialist));
            denied(() -> content.setProfile(who, specialist, profile));
            denied(() -> content.photoUpload(who, specialist, spec));
            denied(() -> content.confirmPhoto(who, specialist, spec));
            assertThat(content.gallery(who, offer)).isEmpty();
        }
        content.setContent("cm-" + u, offer, texts);
    }

    @Test
    @Transactional
    void staffSeeProblemPhotosOnlyOfTheirAssignedOrder() throws Exception {
        JobFlow.Job job = new JobFlow(mvc).jobAtArrived(42);
        UUID partner = partnerOf(job);
        String u = BookingApiTest.uid();
        member("ph-own-" + u, partner, "STAFF");
        member("ph-other-" + u, partner, "STAFF");
        member("ph-view-" + u, partner, "VIEWER");
        jdbc.sql("UPDATE partner_member SET specialist_id = :i WHERE subject = :s")
                .param("i", bookingValue(job, "specialist_id")).param("s", "ph-own-" + u).update();
        String photos = "/api/v1/partner/booking-requests/" + job.id() + "/problem-photos";
        for (String who : new String[] {job.business(), "ph-own-" + u, "ph-view-" + u}) {
            mvc.perform(get(photos).with(BookingApiTest.as(who, "business"))).andExpect(status().isOk());
        }
        mvc.perform(get(photos).with(BookingApiTest.as("ph-other-" + u, "business")))
                .andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("booking_not_found"));
        mvc.perform(get(photos + "/" + UUID.randomUUID() + "/view").with(BookingApiTest.as("ph-other-" + u, "business")))
                .andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("booking_not_found"));
    }

    @Test
    @Transactional
    void managerCannotRevokeAManagerInvitation() throws Exception {
        JobFlow.Job job = new JobFlow(mvc).jobAtArrived(43);
        UUID partner = partnerOf(job);
        String manager = "rm-" + BookingApiTest.uid();
        member(manager, partner, "MANAGER");
        for (String role : new String[] {"MANAGER", "STAFF"}) {
            UUID id = UUID.randomUUID();
            jdbc.sql("INSERT INTO partner_member_invite(id, partner_id, phone, role, invited_by, expires_at) "
                            + "VALUES (:i, :p, :ph, :r, :by, now() + interval '1 day')")
                    .param("i", id).param("p", partner).param("ph", role.equals("MANAGER") ? "+77019990001" : "+77019990002")
                    .param("r", role).param("by", job.business()).update();
            var result = mvc.perform(delete("/api/v1/partner/invitations/" + id).with(BookingApiTest.as(manager, "business")));
            if (role.equals("STAFF")) {
                result.andExpect(status().is2xxSuccessful());
            } else {
                result.andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("insufficient_role"));
                mvc.perform(delete("/api/v1/partner/invitations/" + id).with(BookingApiTest.as(job.business(), "business")))
                        .andExpect(status().is2xxSuccessful());
            }
        }
    }

    @Test
    @Transactional
    void controlCatalogFlagsAreAuditedWithTheOperator() throws Exception {
        JobFlow.Job job = new JobFlow(mvc).jobAtArrived(44);
        UUID offer = bookingValue(job, "offer_id");
        UUID specialist = bookingValue(job, "specialist_id");
        UUID category = jdbc.sql("SELECT id FROM service_category LIMIT 1").query(UUID.class).single();
        mvc.perform(post("/api/v1/control/categories/" + category + "/image/confirm").with(BookingApiTest.control())
                .contentType("application/json").content("{\"contentType\":\"image/png\",\"sizeBytes\":10,\"revision\":\"abcdef012345\"}"))
                .andExpect(status().isNoContent());
        mvc.perform(put("/api/v1/control/services/" + offer + "/featured").with(BookingApiTest.control())
                .contentType("application/json").content("{\"featured\":true}")).andExpect(status().isNoContent());
        mvc.perform(put("/api/v1/control/specialists/" + specialist + "/verification").with(BookingApiTest.control())
                .contentType("application/json").content("{\"verified\":true}")).andExpect(status().isNoContent());
        mvc.perform(put("/api/v1/control/specialists/" + specialist + "/restriction").with(BookingApiTest.control())
                .contentType("application/json").content("{\"restricted\":true,\"reason\":\"test\"}")).andExpect(status().isNoContent());
        assertAudited(category, "category.image");
        assertAudited(offer, "service.feature");
        assertAudited(specialist, "specialist.verify");
        assertAudited(specialist, "specialist.restrict");
    }

    private void assertAudited(UUID resource, String action) {
        assertThat(jdbc.sql("SELECT count(*) FROM control_configuration_event WHERE resource_id = :r AND action = :a AND actor_subject = 'ctl'")
                .param("r", resource.toString()).param("a", action).query(Long.class).single()).isEqualTo(1);
    }
}
