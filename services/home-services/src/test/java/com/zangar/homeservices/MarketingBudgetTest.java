package com.zangar.homeservices;

import com.zangar.homeservices.marketing.application.MarketingScheduler;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.time.YearMonth;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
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
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;

/** Budgets (0 by default), the spend gate on every launch path, the spend journal, the emergency stop and the calendar. */
@SpringBootTest(properties = "zangar.marketing.scheduler-enabled=true")
@AutoConfigureMockMvc
class MarketingBudgetTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) {
        props(r);
        String url = isolatedDatabase("marketing_budget");
        r.add("DB_URL", () -> url);
        r.add("spring.flyway.url", () -> url);
        r.add("zangar.marketing.scheduler-initial-ms", () -> "3600000");
    }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;
    @Autowired MarketingScheduler scheduler;

    private static final String MKT = "/api/v1/control/marketing";
    private final String month = YearMonth.now(java.time.ZoneId.of("Asia/Almaty")).toString();
    private final String today = LocalDate.now(java.time.ZoneId.of("Asia/Almaty")).toString();

    private JsonNode call(MockHttpServletRequestBuilder request, String body, int expected) throws Exception {
        if (body != null) request.contentType("application/json").content(body);
        var response = mvc.perform(request.with(BookingApiTest.control())).andReturn().getResponse();
        assertThat(response.getStatus()).as(response.getContentAsString()).isEqualTo(expected);
        return BookingApiTest.JSON.readTree(response.getContentAsString());
    }

    private void flag(String key, boolean on) throws Exception {
        call(put(MKT + "/flags/" + key), "{\"enabled\":" + on + "}", 200);
    }

    @BeforeEach
    void clean() {
        jdbc.sql("TRUNCATE mkt_ad_spend, mkt_budget_limit, mkt_spend_confirmation, mkt_budget_journal CASCADE").update();
        jdbc.sql("UPDATE mkt_emergency_stop SET engaged = false").update();
        jdbc.sql("UPDATE mkt_campaign SET status = 'ARCHIVED'").update();
    }

    @AfterEach
    void off() throws Exception {
        flag("marketing.ads_paid", false);
        flag("marketing.ai", false);
        flag("marketing.push", false);
    }

    private String campaignJson(String channel, long budget, OffsetDateTime start) {
        return "{\"name\":\"Budget test\",\"objective\":\"acquisition\",\"channel\":\"" + channel + "\",\"cities\":[\"almaty\"],"
                + "\"budgetTotalTenge\":" + budget + ",\"startsAt\":\"" + start + "\",\"endsAt\":\"" + start.plusDays(3) + "\"}";
    }

    private UUID campaign(String channel, long budget, OffsetDateTime start) throws Exception {
        UUID id = UUID.fromString(call(post(MKT + "/campaigns"), campaignJson(channel, budget, start), 201).get("id").asText());
        approveAndSchedule(id);
        return id;
    }

    private UUID paid() throws Exception {
        return campaign("google_ads", 100_000, OffsetDateTime.now().minusHours(1));
    }

    private void approveAndSchedule(UUID id) throws Exception {
        call(post(MKT + "/campaigns/" + id + "/submit"), null, 200);
        call(post(MKT + "/campaigns/" + id + "/approve"), null, 200);
        call(post(MKT + "/campaigns/" + id + "/actions/schedule"), null, 200);
    }

    private void limit(String scope, String key, long amount) throws Exception {
        call(put(MKT + "/budgets"), "{\"scope\":\"" + scope + "\",\"key\":\"" + key + "\",\"month\":\"" + month + "\",\"amountTenge\":" + amount + "}", 200);
    }

    private void limits(UUID campaign) throws Exception {
        limit("global", "", 500_000);
        limit("channel", "google_ads", 500_000);
        limit("city", "almaty", 500_000);
        limit("service", "home-services", 500_000);
        limit("campaign", campaign.toString(), 100_000);
    }

    private void confirm(UUID id, long amount, int expected) throws Exception {
        call(post(MKT + "/campaigns/" + id + "/spend-confirmation"), "{\"amountTenge\":" + amount + "}", expected);
    }

    private void launch(UUID id, int expected, String code) throws Exception {
        JsonNode r = call(post(MKT + "/campaigns/" + id + "/actions/launch"), null, expected);
        if (code != null) assertThat(r.get("code").asText()).isEqualTo(code);
    }

    private String status(UUID id) {
        return jdbc.sql("SELECT status FROM mkt_campaign WHERE id = :id").param("id", id).query(String.class).single();
    }

    private long count(String table) {
        return jdbc.sql("SELECT count(*) FROM " + table).query(Long.class).single();
    }

    @Test
    void paidCampaignNeedsFlagBudgetsAndOwnerConfirmation() throws Exception {
        UUID id = paid();
        launch(id, 409, "paid_ads_disabled");
        flag("marketing.ads_paid", true);
        launch(id, 409, "budget_zero"); // no limit row means 0 KZT
        confirm(id, 100_000, 200);
        launch(id, 409, "budget_zero"); // a confirmation does not replace a budget
        limit("global", "", 500_000);
        limit("channel", "google_ads", 500_000);
        limit("city", "almaty", 500_000);
        limit("service", "home-services", 500_000);
        launch(id, 409, "budget_zero"); // the campaign limit is still 0
        limit("campaign", id.toString(), 100_000);
        limit("city", "almaty", 0);
        launch(id, 409, "budget_zero");
        limit("city", "almaty", 500_000);
        jdbc.sql("TRUNCATE mkt_spend_confirmation").update();
        launch(id, 409, "spend_not_confirmed");
        confirm(id, 99_999, 409); // not the campaign's budget
        confirm(id, 100_000, 200);
        launch(id, 200, null);
        assertThat(status(id)).isEqualTo("ACTIVE");
        assertThat(campaign("in_app_banner", 0, OffsetDateTime.now().minusHours(1))).satisfies(free -> launch(free, 200, null));
    }

    @Test
    void anEditVoidsTheConfirmationAndRetriesAddNothing() throws Exception {
        flag("marketing.ads_paid", true);
        OffsetDateTime start = OffsetDateTime.now().minusHours(1);
        String draft = campaignJson("google_ads", 100_000, start);
        UUID id = UUID.fromString(call(post(MKT + "/campaigns"), draft, 201).get("id").asText());
        call(post(MKT + "/campaigns/" + id + "/submit"), null, 200);
        confirm(id, 100_000, 409); // not approved yet
        call(post(MKT + "/campaigns/" + id + "/approve"), null, 200);
        limits(id);
        confirm(id, 100_000, 200);
        confirm(id, 100_000, 200);
        assertThat(count("mkt_spend_confirmation")).isEqualTo(1);
        call(put(MKT + "/campaigns/" + id), draft, 200); // same values, still an edit
        approveAndSchedule(id);
        launch(id, 409, "spend_not_confirmed");
        confirm(id, 100_000, 200);
        launch(id, 200, null);

        long journal = count("mkt_budget_journal");
        limit("global", "", 500_000);
        assertThat(count("mkt_budget_journal")).isEqualTo(journal);
    }

    @Test
    void spendIsAppendOnlyIdempotentAndExhaustsBudgets() throws Exception {
        flag("marketing.ads_paid", true);
        UUID id = paid();
        limits(id);
        confirm(id, 100_000, 200);
        String entry = "{\"spentOn\":\"" + today + "\",\"amountTenge\":100000,\"campaignId\":\"" + id
                + "\",\"sourceNote\":\"invoice 1\",\"idempotencyKey\":\"spend-key-01\"}";
        long entryId = call(post(MKT + "/spend"), entry, 200).get("id").asLong();
        assertThat(call(post(MKT + "/spend"), entry, 200).get("id").asLong()).isEqualTo(entryId);
        call(post(MKT + "/spend"), entry.replace("100000", "1"), 409);
        assertThat(count("mkt_ad_spend")).isEqualTo(1);
        launch(id, 409, "budget_exhausted");

        JsonNode report = call(get(MKT + "/budgets"), null, 200);
        assertThat(report.get("alerts")).anySatisfy(a -> {
            assertThat(a.get("scope").asText()).isEqualTo("campaign");
            assertThat(a.get("alert").asText()).isEqualTo("exceeded");
            assertThat(a.get("forecastTenge").asLong()).isGreaterThanOrEqualTo(100_000);
        });
        String correction = "{\"amountTenge\":-20000,\"correctsId\":" + entryId + ",\"sourceNote\":\"wrong sum\",\"idempotencyKey\":\"spend-key-02\"}";
        call(post(MKT + "/spend"), correction, 200);
        call(post(MKT + "/spend"), correction, 200);
        call(post(MKT + "/spend"), correction.replace("-20000", "-90000").replace("key-02", "key-03"), 422);
        call(post(MKT + "/spend"), correction.replace("-20000", "0").replace("key-02", "key-04"), 422);
        call(post(MKT + "/spend"), entry.replace("invoice 1", "a  ").replace("key-01", "key-05"), 422);
        assertThat(count("mkt_ad_spend")).isEqualTo(2);
        assertThat(call(get(MKT + "/budgets"), null, 200).get("alerts"))
                .anySatisfy(a -> assertThat(a.get("alert").asText()).isEqualTo("warning"));
        launch(id, 200, null);
        assertThatThrownBy(() -> jdbc.sql("UPDATE mkt_ad_spend SET amount_tenge = 1").update()).hasMessageContaining("append-only");
        assertThatThrownBy(() -> jdbc.sql("DELETE FROM mkt_budget_journal").update()).hasMessageContaining("append-only");
        assertThat(call(get(MKT + "/budgets?month=2020-01"), null, 200).get("forecastUnavailableReason").asText()).isNotBlank();
    }

    @Test
    void concurrentRetriesCreateOneSpendAndOneConfirmation() throws Exception {
        UUID id = paid();
        String entry = "{\"spentOn\":\"" + today + "\",\"amountTenge\":500,\"campaignId\":\"" + id
                + "\",\"sourceNote\":\"invoice 2\",\"idempotencyKey\":\"spend-key-parallel\"}";
        try (var pool = Executors.newFixedThreadPool(6)) {
            List<Future<?>> calls = new ArrayList<>();
            for (int i = 0; i < 6; i++) {
                calls.add(pool.submit(() -> {
                    call(post(MKT + "/spend"), entry, 200);
                    confirm(id, 100_000, 200);
                    return null;
                }));
            }
            for (Future<?> f : calls) f.get();
        }
        assertThat(count("mkt_ad_spend")).isEqualTo(1);
        assertThat(count("mkt_spend_confirmation")).isEqualTo(1);
    }

    @Test
    void schedulerAndAiExecutionCannotBypassTheGate() throws Exception {
        flag("marketing.ads_paid", true);
        flag("marketing.ai", true);
        UUID id = paid();
        scheduler.tick();
        assertThat(status(id)).isEqualTo("SCHEDULED");

        String settings = "{\"autonomyLevel\":3,\"emergencyStop\":false,\"externalOpsEnabled\":true,\"autopilotEnabled\":false,"
                + "\"monthlyLimitMicroUsd\":0,\"maxDailySpendTenge\":900000,\"maxTotalSpendTenge\":900000}";
        call(put(MKT + "/ai/settings"), settings, 200);
        try {
            String approval = call(post(MKT + "/ai/approvals"), "{\"campaignId\":\"" + id + "\"}", 201).get("id").asText();
            call(post(MKT + "/ai/approvals/" + approval + "/decision"), "{\"decision\":\"approve\"}", 200);
            JsonNode executed = call(post(MKT + "/ai/approvals/" + approval + "/execute"), null, 200);
            assertThat(executed.get("status").asText()).isEqualTo("FAILED");
            assertThat(executed.get("failureCode").asText()).isEqualTo("budget_zero");
            assertThat(status(id)).isEqualTo("SCHEDULED");
        } finally {
            call(put(MKT + "/ai/settings"), settings.replace(":3,", ":2,").replace("\"externalOpsEnabled\":true", "\"externalOpsEnabled\":false"), 200);
        }

        limits(id);
        scheduler.tick();
        assertThat(status(id)).isEqualTo("SCHEDULED"); // budgets without the owner's confirmation are not enough
        confirm(id, 100_000, 200);
        scheduler.tick();
        assertThat(status(id)).isEqualTo("ACTIVE");
    }

    @Test
    void emergencyStopPausesPaidBlocksLaunchesAndPushAndIsReleasedExplicitly() throws Exception {
        flag("marketing.ads_paid", true);
        flag("marketing.push", true);
        UUID running = paid();
        limits(running);
        confirm(running, 100_000, 200);
        launch(running, 200, null);
        UUID free = campaign("in_app_banner", 0, OffsetDateTime.now().minusHours(1));
        UUID push = campaign("push", 0, OffsetDateTime.now().minusHours(1));

        JsonNode stop = call(post(MKT + "/emergency-stop/engage"), "{\"reason\":\"test\"}", 200);
        assertThat(stop.get("pausedCampaigns")).hasSize(1);
        assertThat(status(running)).isEqualTo("PAUSED");
        call(post(MKT + "/emergency-stop/engage"), "{\"reason\":\"again\"}", 200);
        assertThat(jdbc.sql("SELECT count(*) FROM mkt_budget_journal WHERE action = 'emergency_engaged'").query(Long.class).single()).isEqualTo(1L);
        assertThat(call(post(MKT + "/campaigns/" + running + "/actions/resume"), null, 409).get("code").asText()).isEqualTo("emergency_stop");
        launch(free, 409, "emergency_stop");
        scheduler.tick();
        assertThat(status(free)).isEqualTo("SCHEDULED");
        assertThat(call(post(MKT + "/campaigns/" + push + "/push/dispatch"), null, 409).get("code").asText()).isEqualTo("emergency_stop");

        call(post(MKT + "/emergency-stop/release"), "{\"reason\":\"test over\"}", 200);
        assertThat(status(running)).isEqualTo("PAUSED"); // releasing resumes nothing
        call(post(MKT + "/campaigns/" + running + "/actions/resume"), null, 200);
        assertThat(jdbc.sql("SELECT count(*) FROM control_configuration_event WHERE action LIKE 'marketing.emergency_stop.%'")
                .query(Long.class).single()).isGreaterThanOrEqualTo(2L);
    }

    @Test
    void calendarMergesCampaignsPromosAndWindowedBanners() throws Exception {
        UUID id = paid();
        String now = OffsetDateTime.now().toString();
        jdbc.sql("""
                INSERT INTO mkt_promo_code (id, code, kind, value, starts_at, ends_at, created_by)
                VALUES (gen_random_uuid(), 'CALENDAR1', 'fixed', 100, now() - interval '1 day', now() + interval '1 day', 'test')
                ON CONFLICT DO NOTHING""").update();
        jdbc.sql("""
                INSERT INTO home_banner (id, title_ru, title_kk, title_en, subtitle_ru, subtitle_kk, subtitle_en, cta_ru, cta_kk, cta_en, action_type, starts_at)
                VALUES (gen_random_uuid(), 'Windowed', 'b', 'c', '', '', '', 'a', 'b', 'c', 'catalog', now() - interval '1 hour')""").update();
        String range = "?from=" + now.replace("+", "%2B") + "&to=" + OffsetDateTime.now().plusDays(5).toString().replace("+", "%2B");
        JsonNode items = call(get(java.net.URI.create(MKT + "/calendar" + range)), null, 200).get("items");
        assertThat(items).extracting(i -> i.get("type").asText()).contains("campaign", "promo_code", "banner");
        assertThat(items).anySatisfy(i -> assertThat(i.get("id").asText()).isEqualTo(id.toString()));
        call(get(MKT + "/calendar?from=2026-02-01T00:00:00Z&to=2026-01-01T00:00:00Z"), null, 422);
    }

    @Test
    void readingDoesNotGrantSpendingRights() throws Exception {
        for (String[] role : new String[][] {{"marketing_manager", "403", "403"}, {"marketing_admin", "200", "403"},
                {"finance", "200", "403"}, {"super_admin", "200", "200"}}) {
            String subject = "budget-" + role[0];
            jdbc.sql("INSERT INTO control_operator (subject, display_name, role, invited_by) VALUES (:s, 'T', :r, 'test') ON CONFLICT DO NOTHING")
                    .param("s", subject).param("r", role[0]).update();
            var who = org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt()
                    .jwt(j -> j.subject(subject).audience(List.of("zangar-api", "zangar-control-api")).claim("azp", "zangar-control"))
                    .authorities(new org.springframework.security.core.authority.SimpleGrantedAuthority("ROLE_control"));
            int engage = mvc.perform(post(MKT + "/emergency-stop/engage").with(who).contentType("application/json").content("{\"reason\":\"r\"}"))
                    .andReturn().getResponse().getStatus();
            int release = mvc.perform(post(MKT + "/emergency-stop/release").with(who).contentType("application/json").content("{\"reason\":\"r\"}"))
                    .andReturn().getResponse().getStatus();
            assertThat(List.of(engage + "", release + "")).as(role[0]).containsExactly(role[1], role[2]);
        }
    }
}
