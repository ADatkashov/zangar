package com.zangar.homeservices;

import com.zangar.homeservices.marketing.application.providers.MarketingMessageService;
import com.zangar.homeservices.marketing.domain.providers.MessageProvider;
import com.zangar.homeservices.marketing.domain.providers.MessageProvider.Delivery;
import com.zangar.homeservices.marketing.domain.providers.MessageProvider.DeliveryResult;
import com.zangar.homeservices.marketing.domain.providers.MessageProvider.OutboundMessage;
import com.zangar.homeservices.marketing.domain.providers.ProviderStatus;
import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.AfterEach;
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

/** Mock providers: 0 KZT blocks a paid launch, no consent means no message, and nothing reaches spend or analytics. */
@SpringBootTest
@AutoConfigureMockMvc
class MarketingProviderApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) {
        props(r);
        String url = isolatedDatabase("marketing_providers");
        r.add("DB_URL", () -> url);
        r.add("spring.flyway.url", () -> url);
    }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;
    @Autowired MarketingMessageService messages;
    @Autowired List<MessageProvider> providers;

    private static final String MKT = "/api/v1/control/marketing";

    private JsonNode call(MockHttpServletRequestBuilder request, String body, int expected) throws Exception {
        if (body != null) request.contentType("application/json").content(body);
        var response = mvc.perform(request.with(BookingApiTest.control())).andReturn().getResponse();
        assertThat(response.getStatus()).as(response.getContentAsString()).isEqualTo(expected);
        return BookingApiTest.JSON.readTree(response.getContentAsString());
    }

    private JsonNode dryRun(String provider, String body, int expected) throws Exception {
        return call(post(MKT + "/providers/" + provider + "/dry-run"), body, expected);
    }

    @AfterEach
    void reset() throws Exception {
        jdbc.sql("UPDATE mkt_emergency_stop SET engaged = false").update();
        call(put(MKT + "/flags/marketing.ads_paid"), "{\"enabled\":false}", 200);
    }

    private UUID approvedCampaign(String channel) throws Exception {
        OffsetDateTime start = OffsetDateTime.now().minusHours(1);
        UUID id = UUID.fromString(call(post(MKT + "/campaigns"), "{\"name\":\"Provider test\",\"objective\":\"acquisition\",\"channel\":\""
                + channel + "\",\"cities\":[\"almaty\"],\"budgetTotalTenge\":100000,\"creative\":{\"title\":\"t\",\"body\":\"b\"},"
                + "\"startsAt\":\"" + start + "\",\"endsAt\":\"" + start.plusDays(3) + "\"}", 201).get("id").asText());
        call(post(MKT + "/campaigns/" + id + "/submit"), null, 200);
        call(post(MKT + "/campaigns/" + id + "/approve"), null, 200);
        call(post(MKT + "/campaigns/" + id + "/actions/schedule"), null, 200);
        return id;
    }

    private static List<String> codes(JsonNode verdict) {
        List<String> out = new ArrayList<>();
        verdict.get("blockers").forEach(b -> out.add(b.get("code").asText()));
        return out;
    }

    private long count(String table) {
        return jdbc.sql("SELECT count(*) FROM " + table).query(Long.class).single();
    }

    @Test
    void listsEveryProviderWithItsStatus() throws Exception {
        List<String> rows = new ArrayList<>();
        call(get(MKT + "/providers"), null, 200).forEach(p -> rows.add(p.get("key").asText() + ":" + p.get("status").asText()));
        assertThat(rows).containsExactly("google_ads:mock", "meta_ads:mock", "tiktok_ads:mock", "yandex_ads:mock",
                "email:mock", "push:not_connected", "sms:mock", "whatsapp:mock");
    }

    @Test
    void zeroBudgetBlocksThePaidLaunchAndSampleFiguresAreNeverStored() throws Exception {
        call(put(MKT + "/flags/marketing.ads_paid"), "{\"enabled\":true}", 200);
        UUID id = approvedCampaign("google_ads");
        long spend = count("mkt_ad_spend");
        long events = count("mkt_event");

        JsonNode ad = dryRun("google_ads", "{\"campaignId\":\"" + id + "\"}", 200).get("ad");
        assertThat(ad.get("gateAllowed").asBoolean()).isFalse();
        assertThat(codes(ad)).contains("budget_zero");
        assertThat(ad.get("validationProblems")).isEmpty();
        assertThat(ad.get("sample").get("mock").asBoolean()).isTrue();
        assertThat(ad.get("sample").get("label").asText()).startsWith("MOCK");
        assertThat(ad.get("draft").get("externalRef").asText()).startsWith("mock-google_ads-");
        // The real launch of the same campaign is refused by the same gate.
        assertThat(call(post(MKT + "/campaigns/" + id + "/actions/launch"), null, 409).get("code").asText()).isEqualTo("budget_zero");

        assertThat(count("mkt_ad_spend")).isEqualTo(spend);
        assertThat(count("mkt_event")).isEqualTo(events);
        assertThat(count("mkt_spend_confirmation")).isZero();
    }

    @Test
    void emergencyStopWrongChannelAndUnsupportedNetworkAreRefused() throws Exception {
        UUID id = approvedCampaign("meta_ads");
        jdbc.sql("UPDATE mkt_emergency_stop SET engaged = true").update();
        String body = "{\"campaignId\":\"" + id + "\"}";
        assertThat(codes(dryRun("meta_ads", body, 200).get("ad"))).contains("emergency_stop", "budget_zero");
        assertThat(codes(dryRun("yandex_ads", body, 200).get("ad"))).contains("channel_not_supported");
        assertThat(dryRun("google_ads", body, 422).get("code").asText()).isEqualTo("channel_mismatch");
        dryRun("meta_ads", "{}", 400);
        dryRun("sms", "{}", 400);
        dryRun("apple_ads", body, 404);
    }

    /** Records what reaches the adapter. */
    private static final class Recording implements MessageProvider {
        final List<OutboundMessage> delivered = new ArrayList<>();
        private final String key;

        Recording(String key) {
            this.key = key;
        }

        @Override public String key() { return key; }
        @Override public String displayName() { return key; }
        @Override public ProviderStatus status() { return ProviderStatus.MOCK; }

        @Override public DeliveryResult deliver(OutboundMessage message) {
            delivered.add(message);
            return new DeliveryResult(Delivery.SIMULATED, null);
        }
    }

    private String recipient(String... consentedChannels) {
        String subject = "provider-" + UUID.randomUUID();
        for (String channel : consentedChannels) {
            jdbc.sql("INSERT INTO mkt_consent (subject, channel, granted) VALUES (:s, :c, true)").param("s", subject).param("c", channel).update();
        }
        // An empty quiet window, so the result does not depend on the clock.
        jdbc.sql("INSERT INTO mkt_delivery_pref (subject, quiet_start_minute, quiet_end_minute, max_per_week) VALUES (:s, 0, 0, 7)")
                .param("s", subject).update();
        return subject;
    }

    @Test
    void noConsentMeansNoMessageOnAnyChannel() throws Exception {
        String none = recipient();
        for (String channel : List.of("push", "email", "sms", "whatsapp")) {
            Recording adapter = new Recording(channel);
            DeliveryResult result = messages.send(adapter, new OutboundMessage(none, null, "t", "b"));
            assertThat(result).isEqualTo(new DeliveryResult(Delivery.NOT_SENT, "no_consent"));
            assertThat(adapter.delivered).isEmpty();
        }
        assertThat(codes(dryRun("email", "{\"recipient\":\"" + none + "\"}", 200).get("message"))).containsExactly("no_consent");
    }

    @Test
    void consentAllowsOnlyASimulationAndSuppressionStillApplies() throws Exception {
        String subject = recipient("sms");
        MessageProvider sms = providers.stream().filter(p -> "sms".equals(p.key())).findFirst().orElseThrow();
        OutboundMessage message = new OutboundMessage(subject, null, "t", "b");
        assertThat(messages.send(sms, message).delivery()).isEqualTo(Delivery.SIMULATED);
        assertThat(dryRun("sms", "{\"recipient\":\"" + subject + "\"}", 200).get("message").get("wouldSend").asBoolean()).isTrue();
        // Consent is per channel.
        assertThat(codes(dryRun("email", "{\"recipient\":\"" + subject + "\"}", 200).get("message"))).containsExactly("no_consent");

        jdbc.sql("UPDATE mkt_delivery_pref SET max_per_week = 0 WHERE subject = :s").param("s", subject).update();
        assertThat(messages.send(sms, message).reason()).isEqualTo("weekly_cap");
        jdbc.sql("UPDATE mkt_emergency_stop SET engaged = true").update();
        assertThat(messages.send(sms, message).reason()).isEqualTo("emergency_stop");
    }

    @Test
    void pushDryRunSendsNothingAndReportsWhatIsMissing() throws Exception {
        String subject = recipient("push");
        long sends = count("mkt_push_send");
        assertThat(codes(dryRun("push", "{\"recipient\":\"" + subject + "\"}", 200).get("message")))
                .containsExactly("push_disabled", "push_provider_unavailable", "no_device");
        assertThat(count("mkt_push_send")).isEqualTo(sends);
    }
}
