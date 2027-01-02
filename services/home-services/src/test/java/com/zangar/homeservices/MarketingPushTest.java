package com.zangar.homeservices;

import com.zangar.homeservices.notifications.domain.PushContent;
import com.zangar.homeservices.notifications.domain.PushProvider;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.CopyOnWriteArrayList;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import tools.jackson.databind.JsonNode;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** Marketing push: consent, quiet hours, weekly cap, at-most-once, locale texts, and campaign preconditions. */
@SpringBootTest
@AutoConfigureMockMvc
@Import(MarketingPushTest.Stub.class)
class MarketingPushTest extends IntegrationBase {
    record Sent(String token, PushContent content, Map<String, String> data) {}

    static final List<Sent> SENT = new CopyOnWriteArrayList<>();

    @TestConfiguration
    static class Stub {
        @Bean PushProvider marketingStubProvider() {
            return (token, content, data) -> { SENT.add(new Sent(token, content, data)); return PushProvider.Result.SENT; };
        }
    }

    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    private static final String CTL = "/api/v1/control/marketing";

    private JsonNode body(MvcResult r) throws Exception { return BookingApiTest.JSON.readTree(r.getResponse().getContentAsString()); }

    private void flag(boolean on) throws Exception {
        mvc.perform(put(CTL + "/flags/marketing.push").with(BookingApiTest.control()).contentType("application/json").content("{\"enabled\":" + on + "}"))
                .andExpect(status().isOk());
    }

    private String user(String tag, boolean consent, boolean device, String locale) {
        String s = tag + "-" + UUID.randomUUID();
        jdbc.sql("INSERT INTO user_profile (subject, display_name) VALUES (:s, 'Push')").param("s", s).update();
        if (consent) jdbc.sql("INSERT INTO mkt_consent (subject, channel, granted) VALUES (:s, 'push', true)").param("s", s).update();
        // No quiet hours and a generous cap unless a test overrides them (the default window would make the result depend on the clock).
        jdbc.sql("INSERT INTO mkt_delivery_pref (subject, quiet_start_minute, quiet_end_minute, max_per_week) VALUES (:s, 0, 0, 7)").param("s", s).update();
        if (device) {
            UUID id = UUID.randomUUID();
            jdbc.sql("INSERT INTO notification_device(id,subject,app,installation_id,token,locale,updated_at) VALUES (:id,:s,'client',:id,:t,:l,now())")
                    .param("id", id).param("s", s).param("t", id.toString().repeat(4)).param("l", locale).update();
        }
        return s;
    }

    private UUID segment() {
        UUID id = UUID.randomUUID();
        jdbc.sql("INSERT INTO mkt_segment (id, name, rule, created_by) VALUES (:id, 'push seg', CAST(:r AS jsonb), 'test')")
                .param("id", id).param("r", "{\"all\":[{\"field\":\"orders_completed\",\"op\":\"eq\",\"value\":0}]}").update();
        return id;
    }

    private UUID campaign(UUID segment, String status, String approval, String creative) {
        UUID id = UUID.randomUUID();
        jdbc.sql("""
                INSERT INTO mkt_campaign (id, name, objective, channel, status, approval_status, audience, creative, created_by)
                VALUES (:id, 'Push', 'retention', 'push', :st, :ap, CAST(:aud AS jsonb), CAST(:cr AS jsonb), 'test')""")
                .param("id", id).param("st", status).param("ap", approval).param("aud", "{\"segmentId\":\"" + segment + "\"}").param("cr", creative).update();
        return id;
    }

    private static final String CREATIVE = "{\"title\":{\"ru\":\"Скидка\",\"kk\":\"Жеңілдік\",\"en\":\"Discount\"},\"body\":\"Заказывайте уборку\"}";

    private JsonNode dispatch(UUID campaign, int expected) throws Exception {
        MvcResult r = mvc.perform(post(CTL + "/campaigns/" + campaign + "/push/dispatch?batch=500").with(BookingApiTest.control())).andExpect(status().is(expected)).andReturn();
        return body(r);
    }

    @Test void sendsOnlyToConsentedRespectsQuietHoursAndCapAndIsAtMostOnce() throws Exception {
        flag(true);
        try {
            String ok = user("ok", true, true, "kk");
            String okEn = user("oken", true, true, "en");
            String noConsent = user("nc", false, true, "ru");
            String noDevice = user("nd", true, false, "ru");
            String quiet = user("q", true, true, "ru");
            String capped = user("cap", true, true, "ru");
            // No quiet hours here, but the platform published a window from elsewhere that covers now.
            String quietElsewhere = user("qe", true, true, "ru");
            ZonedDateTime now = ZonedDateTime.now(ZoneId.of("Asia/Almaty"));
            int m = now.getHour() * 60 + now.getMinute();
            jdbc.sql("UPDATE mkt_delivery_pref SET quiet_start_minute = :a, quiet_end_minute = :b WHERE subject = :s")
                    .param("s", quiet).param("a", (m + 1440 - 30) % 1440).param("b", (m + 120) % 1440).update();
            jdbc.sql("UPDATE mkt_delivery_pref SET max_per_week = 0 WHERE subject = :s").param("s", capped).update();
            jdbc.sql("INSERT INTO global_restriction (subject, kind, scope, name, value) VALUES "
                            + "(:s, 'quiet', 'CLIENT', 'quietStartMinute', :a), (:s, 'quiet', 'CLIENT', 'quietEndMinute', :b)")
                    .param("s", quietElsewhere).param("a", (m + 1440 - 30) % 1440).param("b", (m + 120) % 1440).update();
            UUID seg = segment();
            UUID c = campaign(seg, "ACTIVE", "approved", CREATIVE);
            SENT.clear();
            JsonNode r = dispatch(c, 200);
            assertThat(r.get("sent").asInt()).isGreaterThanOrEqualTo(2);
            assertThat(r.get("noDevice").asInt()).isGreaterThanOrEqualTo(1);
            assertThat(r.get("deferredQuietHours").asInt()).isGreaterThanOrEqualTo(1);
            assertThat(r.get("deferredWeeklyCap").asInt()).isGreaterThanOrEqualTo(1);
            List<String> tokens = SENT.stream().map(Sent::token).toList();
            assertThat(tokens).doesNotHaveDuplicates();
            Sent kk = SENT.stream().filter(x -> x.token().equals(token(ok))).findFirst().orElseThrow();
            assertThat(kk.content().title()).isEqualTo("Жеңілдік");
            assertThat(kk.content().body()).isEqualTo("Заказывайте уборку");
            assertThat(kk.content().category()).isEqualTo("zangar_marketing");
            assertThat(kk.data()).containsEntry("domain", "marketing").containsEntry("campaignId", c.toString())
                    // The apps drop a push without eventId and action, so a tap on it would do nothing.
                    .containsEntry("app", "client").containsEntry("action", "campaign").containsEntry("eventId", "campaign:" + c);
            assertThat(SENT.stream().filter(x -> x.token().equals(token(okEn))).findFirst().orElseThrow().content().title()).isEqualTo("Discount");
            assertThat(tokens).doesNotContain(token(noConsent), token(quiet), token(capped), token(quietElsewhere));
            // At-most-once: a second dispatch reaches nobody it already handled. Deferred people stay deferred.
            SENT.clear();
            JsonNode again = dispatch(c, 200);
            assertThat(again.get("sent").asInt()).isZero();
            assertThat(SENT).isEmpty();
            assertThat(sendStatus(c, noDevice)).isEqualTo("no_device");
            assertThat(jdbc.sql("SELECT count(*) FROM mkt_push_send WHERE campaign_id = :c AND subject IN (:a, :b)").param("c", c).param("a", quiet).param("b", capped)
                    .query(Long.class).single()).isZero();
            // Consent withdrawn before a later dispatch of another campaign: nothing is sent.
            jdbc.sql("UPDATE mkt_consent SET granted = false WHERE subject = :s").param("s", ok).update();
            UUID c2 = campaign(seg, "ACTIVE", "approved", CREATIVE);
            SENT.clear();
            dispatch(c2, 200);
            assertThat(SENT.stream().map(Sent::token)).doesNotContain(token(ok));
            JsonNode rep = body(mvc.perform(get(CTL + "/campaigns/" + c + "/push/report").with(BookingApiTest.control())).andExpect(status().isOk()).andReturn());
            assertThat(rep.get("sent").asLong()).isGreaterThanOrEqualTo(2L);
        } finally {
            flag(false);
        }
    }

    private String token(String subject) {
        return jdbc.sql("SELECT token FROM notification_device WHERE subject = :s").param("s", subject).query(String.class).single();
    }

    private String sendStatus(UUID c, String subject) {
        return jdbc.sql("SELECT status FROM mkt_push_send WHERE campaign_id = :c AND subject = :s").param("c", c).param("s", subject).query(String.class).single();
    }

    @Test void preconditionsAreEnforced() throws Exception {
        UUID seg = segment();
        flag(false);
        dispatch(campaign(seg, "ACTIVE", "approved", CREATIVE), 404); // feature off
        flag(true);
        try {
            dispatch(campaign(seg, "DRAFT", "approved", CREATIVE), 409);
            dispatch(campaign(seg, "ACTIVE", "pending", CREATIVE), 409);
            dispatch(campaign(seg, "ACTIVE", "approved", "{\"title\":\"x\"}"), 409);
            dispatch(campaign(seg, "ACTIVE", "approved", "{\"title\":\"" + "T".repeat(66) + "\",\"body\":\"b\"}"), 409);
            dispatch(UUID.randomUUID(), 404);
            mvc.perform(post(CTL + "/campaigns/" + UUID.randomUUID() + "/push/dispatch").with(BookingApiTest.as("x", "consumer"))).andExpect(status().isForbidden());
        } finally {
            flag(false);
        }
    }
}
