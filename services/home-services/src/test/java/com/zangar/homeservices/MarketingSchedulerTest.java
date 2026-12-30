package com.zangar.homeservices;

import com.zangar.homeservices.marketing.application.MarketingScheduler;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** The scheduler launches approved campaigns at the start of their period, completes them at the end, and never launches paid channels while that flag is off. */
@SpringBootTest
@AutoConfigureMockMvc
@TestPropertySource(properties = {"zangar.marketing.scheduler-enabled=true", "zangar.marketing.scheduler-initial-ms=86400000", "zangar.marketing.scheduler-ms=86400000"})
class MarketingSchedulerTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MarketingScheduler scheduler;
    @Autowired JdbcClient jdbc;
    @Autowired MockMvc mvc;

    private UUID campaign(String channel, String status, String approval, String start, String end) {
        UUID id = UUID.randomUUID();
        jdbc.sql("INSERT INTO mkt_campaign (id, name, objective, channel, status, approval_status, starts_at, ends_at, created_by) VALUES (:id, 'S', 'retention', :ch, :st, :ap, now() + CAST(:s AS interval), now() + CAST(:e AS interval), 'test')")
                .param("id", id).param("ch", channel).param("st", status).param("ap", approval).param("s", start).param("e", end).update();
        return id;
    }

    private String campaignStatus(UUID id) {
        return jdbc.sql("SELECT status FROM mkt_campaign WHERE id = :id").param("id", id).query(String.class).single();
    }

    @Test void pausesARunningPaidCampaignThatNoLongerPassesTheSpendGate() {
        UUID paid = campaign("google_ads", "ACTIVE", "approved", "-1 hour", "1 day");
        UUID free = campaign("organic", "ACTIVE", "approved", "-1 hour", "1 day");
        scheduler.tick();
        assertThat(campaignStatus(paid)).isEqualTo("PAUSED");
        assertThat(campaignStatus(free)).isEqualTo("ACTIVE");
    }

    @Test void launchesAndCompletesByPeriodAndRespectsPaidChannelFlag() throws Exception {
        mvc.perform(put("/api/v1/control/marketing/flags/marketing.ads_paid").with(BookingApiTest.control()).contentType("application/json").content("{\"enabled\":false}"))
                .andExpect(status().isOk());
        UUID due = campaign("in_app_banner", "SCHEDULED", "approved", "-1 hour", "1 day");
        UUID future = campaign("in_app_banner", "SCHEDULED", "approved", "1 hour", "1 day");
        UUID unapproved = campaign("in_app_banner", "SCHEDULED", "pending", "-1 hour", "1 day");
        UUID paid = campaign("google_ads", "SCHEDULED", "approved", "-1 hour", "1 day");
        UUID ended = campaign("in_app_banner", "ACTIVE", "approved", "-2 days", "-1 hour");
        UUID paused = campaign("in_app_banner", "PAUSED", "approved", "-2 days", "-1 hour");
        scheduler.tick();
        assertThat(campaignStatus(due)).isEqualTo("ACTIVE");
        assertThat(campaignStatus(future)).isEqualTo("SCHEDULED");
        assertThat(campaignStatus(unapproved)).isEqualTo("SCHEDULED");
        assertThat(campaignStatus(paid)).isEqualTo("SCHEDULED");
        assertThat(campaignStatus(ended)).isEqualTo("COMPLETED");
        assertThat(campaignStatus(paused)).isEqualTo("COMPLETED");
        assertThat(jdbc.sql("SELECT count(*) FROM mkt_campaign_event WHERE campaign_id = :id AND actor_subject = 'system:scheduler'").param("id", due)
                .query(Long.class).single()).isEqualTo(1L);
        scheduler.tick(); // idempotent
        assertThat(jdbc.sql("SELECT count(*) FROM mkt_campaign_event WHERE campaign_id = :id").param("id", due).query(Long.class).single()).isEqualTo(1L);
    }
}
