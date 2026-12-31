package com.zangar.homeservices;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.zangar.homeservices.disputes.infrastructure.DisputeRepository;
import com.zangar.homeservices.notifications.application.PushWorker;
import com.zangar.homeservices.notifications.domain.PushProvider;
import com.zangar.homeservices.notifications.infrastructure.NotificationOutboxRepository;
import com.zangar.homeservices.onboarding.infrastructure.BusinessApplicationRepository;
import io.micrometer.core.instrument.simple.SimpleMeterRegistry;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;
import org.springframework.transaction.annotation.Transactional;

/** One application check per foreign key removed for ADR-024 stage 4 (V90): an unknown id is never stored. */
@SpringBootTest
@AutoConfigureMockMvc
class CrossBoundaryReferencesApiTest extends IntegrationBase {
    @Autowired com.zangar.homeservices.operators.application.OperatorDirectory operators;
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient db;
    @Autowired BusinessApplicationRepository applications;
    @Autowired DisputeRepository disputes;

    private long rows(String table, String column, UUID id) {
        return db.sql("SELECT count(*) FROM " + table + " WHERE " + column + " = :id").param("id", id).query(Long.class).single();
    }

    private static void rejected(ResultActions r, int code, String error) throws Exception {
        r.andExpect(status().is(code)).andExpect(jsonPath("$.code").value(error));
    }

    @Test
    void homeBannerCampaign() throws Exception {
        UUID unknown = UUID.randomUUID();
        rejected(mvc.perform(post("/api/v1/control/banners").with(BookingApiTest.control()).contentType("application/json").content(
                "{\"titleRu\":\"Т\",\"titleKk\":\"Т\",\"titleEn\":\"T\",\"ctaRu\":\"О\",\"ctaKk\":\"О\",\"ctaEn\":\"O\","
                        + "\"actionType\":\"catalog\",\"sortOrder\":1,\"campaignId\":\"" + unknown + "\"}")), 422, "campaign_not_found");
        assertThat(rows("home_banner", "campaign_id", unknown)).isZero();
    }

    @Test
    void promoRedemptionOrder() throws Exception {
        promoFlags(db, true);
        UUID unknown = UUID.randomUUID();
        rejected(mvc.perform(post("/api/v1/me/marketing/orders/" + unknown + "/promo").with(BookingApiTest.as("cb-user", "consumer"))
                .contentType("application/json").content("{\"code\":\"ANYCODE\"}")), 404, "order_not_found");
        assertThat(rows("mkt_promo_redemption", "order_id", unknown)).isZero();
    }

    @Test
    void partnerMemberSpecialist() throws Exception {
        String business = "cb-" + BookingApiTest.uid();
        mvc.perform(post("/api/v1/control/partners").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"name\":\"CB " + business + "\",\"memberSubject\":\"" + business + "\"}")).andExpect(status().isCreated());
        UUID unknown = UUID.randomUUID();
        rejected(mvc.perform(put("/api/v1/partner/members/" + business + "/specialist").with(BookingApiTest.as(business, "business"))
                .contentType("application/json").content("{\"specialistId\":\"" + unknown + "\"}")), 404, "specialist_not_found");
        assertThat(rows("partner_member", "specialist_id", unknown)).isZero();
    }

    @Test
    void supportRequestBooking() throws Exception {
        UUID unknown = UUID.randomUUID();
        rejected(mvc.perform(put("/api/v1/me/support-requests/" + UUID.randomUUID()).with(BookingApiTest.as("cb-" + BookingApiTest.uid(), "consumer"))
                .contentType("application/json")
                .content("{\"category\":\"order\",\"bookingId\":\"" + unknown + "\",\"message\":\"Where is it?\"}")), 404, "booking_not_found");
        assertThat(rows("support_request", "booking_id", unknown)).isZero();
    }

    @Test
    void threadPhotoDisputeAndMessage() throws Exception {
        var flow = new JobFlow(mvc);
        var job = flow.jobAtArrived(9);
        flow.finish(job);
        String path = "/api/v1/booking-requests/" + job.id() + "/disputes";
        String created = mvc.perform(post(path).with(BookingApiTest.as(job.client(), "consumer")).contentType("application/json")
                .content("{\"reason\":\"price\",\"description\":\"d\"}")).andExpect(status().isCreated()).andReturn()
                .getResponse().getContentAsString();
        UUID dispute = UUID.fromString(BookingApiTest.JSON.readTree(created).get("id").asString());

        UUID unknown = UUID.randomUUID();
        rejected(mvc.perform(post(path + "/" + unknown + "/photos").with(BookingApiTest.as(job.client(), "consumer"))
                .contentType("application/json").content("{\"contentType\":\"image/png\",\"sizeBytes\":10}")), 404, "dispute_not_found");
        assertThat(rows("thread_photo", "dispute_id", unknown)).isZero();

        // A photo is linked only to a message of the same dispute that exists.
        UUID photo = UUID.randomUUID();
        db.sql("INSERT INTO thread_photo(id, owner_subject, dispute_id, content_type, size_bytes, storage_key, status) "
                        + "VALUES (:id, :o, :d, 'image/png', 1, :k, 'uploaded')")
                .param("id", photo).param("o", job.client()).param("d", dispute).param("k", "cb/" + photo).update();
        UUID unknownMessage = UUID.randomUUID();
        assertThat(disputes.attachDisputePhotos(dispute, unknownMessage, job.client(), List.of(photo))).isFalse();
        assertThat(rows("thread_photo", "dispute_message_id", unknownMessage)).isZero();
        UUID message = UUID.randomUUID();
        mvc.perform(post(path + "/" + dispute + "/messages").with(BookingApiTest.as(job.client(), "consumer")).contentType("application/json")
                .content("{\"id\":\"" + message + "\",\"body\":\"see photo\",\"photoIds\":[\"" + photo + "\"]}")).andExpect(status().isCreated());
        assertThat(rows("thread_photo", "dispute_message_id", message)).isOne();
    }

    @Test
    @Transactional
    void businessApplicationPartner() {
        UUID application = UUID.randomUUID();
        db.sql("INSERT INTO business_application(id, subject) VALUES (:id, :s)").param("id", application).param("s", "cb-" + application).update();
        UUID unknown = UUID.randomUUID();
        assertThatThrownBy(() -> applications.markActive(application, unknown)).isInstanceOf(IllegalStateException.class);
        assertThat(rows("business_application", "partner_id", unknown)).isZero();
    }

    @Test
    @Transactional
    void outboxDevice() {
        // Queued rows come from notification_device itself; a row left behind by a concurrent removal is deleted, not sent.
        UUID unknown = UUID.randomUUID();
        db.sql("INSERT INTO notification_outbox(event_key,action,device_id,subject,app,due_at) "
                + "VALUES (:k,'confirm',:d,'cb-gone','client','-infinity')").param("k", "cb:" + unknown).param("d", unknown).update();
        var worker = new PushWorker(new NotificationOutboxRepository(db), (token, content, data) -> {
            assertThat(token).doesNotContain(unknown.toString());
            return PushProvider.Result.SENT;
        }, new SimpleMeterRegistry(), operators);
        for (int i = 0; i < 50 && rows("notification_outbox", "device_id", unknown) > 0; i++) worker.deliverOne();
        assertThat(rows("notification_outbox", "device_id", unknown)).isZero();
    }
}
