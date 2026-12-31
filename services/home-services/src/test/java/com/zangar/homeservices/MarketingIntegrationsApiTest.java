package com.zangar.homeservices;

import com.zangar.homeservices.marketing.domain.providers.MessageProvider;
import com.zangar.homeservices.marketing.domain.providers.MessageProvider.OutboundMessage;
import com.zangar.homeservices.marketing.domain.providers.SpendLedger;
import com.zangar.homeservices.marketing.application.providers.MarketingMessageService;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import tools.jackson.databind.JsonNode;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;

/** One live network (Meta, against a stub), one live SMS provider, one enabled but keyless one: the service starts with all. */
@SpringBootTest(properties = {
        "zangar.integrations.ads.meta.enabled=true", "zangar.integrations.ads.meta.access-token=test-token",
        "zangar.integrations.ads.meta.ad-account-id=42", "zangar.integrations.messaging.sms.enabled=true",
        "zangar.integrations.messaging.sms.api-key=test-key", "zangar.integrations.messaging.sms.price-tiyn=100",
        "zangar.integrations.messaging.email.enabled=true"})
@AutoConfigureMockMvc
class MarketingIntegrationsApiTest extends IntegrationBase {
    private static final StubProvider STUB = new StubProvider();

    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) {
        props(r);
        String url = isolatedDatabase("marketing_integrations");
        r.add("DB_URL", () -> url);
        r.add("spring.flyway.url", () -> url);
        r.add("zangar.integrations.ads.meta.base-url", STUB::url);
        r.add("zangar.integrations.messaging.sms.base-url", STUB::url);
    }

    @AfterAll
    static void stop() {
        STUB.close();
    }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;
    @Autowired List<MessageProvider> providers;
    @Autowired MarketingMessageService messages;
    @Autowired SpendLedger ledger;

    private static final String MKT = "/api/v1/control/marketing";

    private JsonNode call(MockHttpServletRequestBuilder request, String body, int expected) throws Exception {
        if (body != null) request.contentType("application/json").content(body);
        var response = mvc.perform(request.with(BookingApiTest.control())).andReturn().getResponse();
        assertThat(response.getStatus()).as(response.getContentAsString()).isEqualTo(expected);
        return BookingApiTest.JSON.readTree(response.getContentAsString());
    }

    @Test void reportsWhatEachIntegrationStillNeeds() throws Exception {
        var rows = new java.util.HashMap<String, String>();
        JsonNode list = call(get(MKT + "/integrations"), null, 200);
        list.forEach(i -> rows.put(i.get("key").asString(), i.get("configuration").asString()));
        assertThat(rows).containsEntry("meta_ads", "configured").containsEntry("sms", "configured")
                .containsEntry("email", "not_configured").containsEntry("google_ads", "not_configured")
                .containsEntry("openai", "not_configured").containsEntry("anthropic", "not_configured")
                .containsEntry("gemini", "not_configured").hasSize(10);
        assertThat(list.toString()).contains("ZANGAR_EMAIL_API_KEY").doesNotContain("test-token", "test-key");
    }

    @Test void theLimitIsDurableAndZeroAllowsNothing() {
        assertThat(ledger.reserve("whatsapp", 1, 0)).isFalse();
        assertThat(ledger.reserve("whatsapp", 60, 100)).isTrue();
        assertThat(ledger.reserve("whatsapp", 60, 100)).isFalse();
        ledger.adjust("whatsapp", -60);
        assertThat(ledger.reserve("whatsapp", 100, 100)).isTrue();
    }

    @Test void aLiveChannelStaysBehindTheFlagAndSendsNothing() {
        String subject = "int-" + UUID.randomUUID();
        jdbc.sql("INSERT INTO mkt_consent (subject, channel, granted) VALUES (:s, 'sms', true)").param("s", subject).update();
        jdbc.sql("INSERT INTO mkt_delivery_pref (subject, quiet_start_minute, quiet_end_minute, max_per_week) VALUES (:s, 0, 0, 7)")
                .param("s", subject).update();
        MessageProvider sms = providers.stream().filter(p -> "sms".equals(p.key())).findFirst().orElseThrow();
        var message = new OutboundMessage(subject, null, "t", "b");
        assertThat(messages.send(sms, message).reason()).isEqualTo("external_providers_disabled");
    }

    @Test void aPausedCampaignNeedsTheSpendGateAndIsCreatedOnce() throws Exception {
        OffsetDateTime start = OffsetDateTime.now().minusHours(1);
        String id = call(post(MKT + "/campaigns"), "{\"name\":\"Live test\",\"objective\":\"acquisition\",\"channel\":\"meta_ads\","
                + "\"cities\":[\"almaty\"],\"budgetTotalTenge\":1000,\"creative\":{\"title\":\"t\",\"body\":\"b\"},"
                + "\"startsAt\":\"" + start + "\",\"endsAt\":\"" + start.plusDays(3) + "\"}", 201).get("id").asString();
        call(post(MKT + "/campaigns/" + id + "/submit"), null, 200);
        call(post(MKT + "/campaigns/" + id + "/approve"), null, 200);
        String body = "{\"campaignId\":\"" + id + "\"}";
        String path = MKT + "/providers/meta_ads/campaigns";
        assertThat(call(post(path), body, 404).get("code").asString()).isEqualTo("feature_disabled");
        call(put(MKT + "/flags/marketing.external_providers"), "{\"enabled\":true}", 200);
        // No budget line, no confirmation, paid ads off: the gate refuses and the network is not called.
        call(post(path), body, 409);
        assertThat(STUB.seen).isEmpty();
        call(put(MKT + "/flags/marketing.ads_paid"), "{\"enabled\":true}", 200);
        jdbc.sql("INSERT INTO mkt_provider_campaign (provider, campaign_id, status, external_ref, created_by) "
                + "VALUES ('meta_ads', :c::uuid, 'created', 'c-9', 'ctl')").param("c", id).update();
        JsonNode existing = call(post(path), body, 200);
        assertThat(existing.get("externalRef").asString()).isEqualTo("c-9");
        assertThat(STUB.seen).isEmpty();
        STUB.answers = s -> new StubProvider.Answer(200, "{\"data\":[{\"spend\":\"3\",\"impressions\":\"9\",\"clicks\":\"1\"}]}");
        assertThat(call(get(MKT + "/providers/meta_ads/cost?from=2026-01-01&to=2026-01-31"), null, 200).get("spend").asString())
                .isEqualTo("3");
        assertThat(call(get(MKT + "/providers/google_ads/cost?from=2026-01-01&to=2026-01-31"), null, 409).get("code").asString())
                .isEqualTo("provider_not_configured");
        call(put(MKT + "/flags/marketing.external_providers"), "{\"enabled\":false}", 200);
        call(put(MKT + "/flags/marketing.ads_paid"), "{\"enabled\":false}", 200);
    }
}
