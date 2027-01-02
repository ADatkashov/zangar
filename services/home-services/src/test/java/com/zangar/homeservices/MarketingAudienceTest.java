package com.zangar.homeservices;

import com.zangar.homeservices.notifications.domain.PushContent;
import com.zangar.homeservices.notifications.domain.PushProvider;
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
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import tools.jackson.databind.JsonNode;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** Pro and Business audiences: consent is independent per audience, and a campaign reaches only its audience's app. */
@SpringBootTest
@AutoConfigureMockMvc
@Import(MarketingAudienceTest.Stub.class)
class MarketingAudienceTest extends IntegrationBase {
    record Sent(String token, PushContent content, Map<String, String> data) {}

    static final List<Sent> SENT = new CopyOnWriteArrayList<>();

    @TestConfiguration
    static class Stub {
        @Bean PushProvider audienceStubProvider() {
            return (token, content, data) -> { SENT.add(new Sent(token, content, data)); return PushProvider.Result.SENT; };
        }
    }

    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    private static final String CTL = "/api/v1/control/marketing";
    private static final String CLIENT = "/api/v1/me/marketing/consent";
    private static final String PRO = "/api/v1/pro/marketing/consent";
    private static final String BUSINESS = "/api/v1/partner/marketing/consent";

    private JsonNode body(MvcResult r) throws Exception { return BookingApiTest.JSON.readTree(r.getResponse().getContentAsString()); }

    private JsonNode consent(String path, String subject, String role) throws Exception {
        return body(mvc.perform(get(path).with(BookingApiTest.as(subject, role))).andExpect(status().isOk()).andReturn());
    }

    private void grant(String path, String subject, String role, String json) throws Exception {
        mvc.perform(put(path).with(BookingApiTest.as(subject, role)).contentType("application/json").content(json)).andExpect(status().isOk());
    }

    private void flag(boolean on) throws Exception {
        mvc.perform(put(CTL + "/flags/marketing.push").with(BookingApiTest.control()).contentType("application/json").content("{\"enabled\":" + on + "}"))
                .andExpect(status().isOk());
    }

    private UUID partner(String city) {
        UUID id = UUID.randomUUID();
        jdbc.sql("INSERT INTO partner (id, name, city) VALUES (:id, 'Audience Co', :c)").param("id", id).param("c", city).update();
        return id;
    }

    /** One account that is a customer, a specialist and a business user at once, with a device in each app. */
    private String everyRole(UUID partner, String locale) {
        String s = "aud-" + UUID.randomUUID();
        jdbc.sql("INSERT INTO user_profile (subject, display_name) VALUES (:s, 'Audience')").param("s", s).update();
        jdbc.sql("INSERT INTO specialist (id, partner_id, subject, name) VALUES (:id, :p, :s, 'Spec')")
                .param("id", UUID.randomUUID()).param("p", partner).param("s", s).update();
        jdbc.sql("INSERT INTO partner_member (subject, partner_id) VALUES (:s, :p)").param("s", s).param("p", partner).update();
        for (String app : List.of("client", "pro", "business")) {
            UUID id = UUID.randomUUID();
            jdbc.sql("INSERT INTO notification_device(id,subject,app,installation_id,token,locale,updated_at) VALUES (:id,:s,:a,:id,:t,:l,now())")
                    .param("id", id).param("s", s).param("a", app).param("t", token(app, s)).param("l", locale).update();
        }
        return s;
    }

    private static String token(String app, String subject) {
        return app + "-token-" + subject;
    }

    private UUID segment(String audience, String rule) throws Exception {
        JsonNode created = body(mvc.perform(post(CTL + "/segments").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"name\":\"" + audience + " " + UUID.randomUUID() + "\",\"audience\":\"" + audience + "\",\"rule\":" + rule + "}"))
                .andExpect(status().isCreated()).andReturn());
        assertThat(created.get("audience").asString()).isEqualTo(audience);
        return UUID.fromString(created.get("id").asString());
    }

    private UUID campaign(String recipients, UUID segment) {
        UUID id = UUID.randomUUID();
        String aud = "{\"segmentId\":\"" + segment + "\"" + (recipients == null ? "" : ",\"recipients\":\"" + recipients + "\"") + "}";
        jdbc.sql("""
                INSERT INTO mkt_campaign (id, name, objective, channel, status, approval_status, audience, creative, created_by)
                VALUES (:id, 'Aud', 'retention', 'push', 'ACTIVE', 'approved', CAST(:aud AS jsonb), CAST(:cr AS jsonb), 'test')""")
                .param("id", id).param("aud", aud)
                .param("cr", "{\"title\":{\"ru\":\"Новость\",\"kk\":\"Жаңалық\",\"en\":\"News\"},\"body\":\"Текст\"}").update();
        return id;
    }

    private JsonNode dispatch(UUID campaign, int expected) throws Exception {
        return body(mvc.perform(post(CTL + "/campaigns/" + campaign + "/push/dispatch?batch=500").with(BookingApiTest.control()))
                .andExpect(status().is(expected)).andReturn());
    }

    private static List<String> tokensOf(String subject) {
        return SENT.stream().map(Sent::token).filter(t -> t.endsWith(subject)).toList();
    }

    @Test void consentIsSeparatePerAudienceAndNeverCrosses() throws Exception {
        String s = everyRole(partner("almaty"), "ru");
        grant(CLIENT, s, "consumer", "{\"push\":true,\"maxPerWeek\":1}");
        assertThat(consent(PRO, s, "pro").get("push").asBoolean()).isFalse();
        assertThat(consent(BUSINESS, s, "business").get("push").asBoolean()).isFalse();
        assertThat(consent(PRO, s, "pro").get("maxPerWeek").asInt()).isEqualTo(3);
        grant(PRO, s, "pro", "{\"push\":true,\"quietStartMinute\":0,\"quietEndMinute\":0}");
        grant(CLIENT, s, "consumer", "{\"push\":false}");
        assertThat(consent(PRO, s, "pro").get("push").asBoolean()).isTrue();
        assertThat(consent(CLIENT, s, "consumer").get("maxPerWeek").asInt()).isEqualTo(1);
        assertThat(consent(BUSINESS, s, "business").get("push").asBoolean()).isFalse();
        grant(PRO, s, "pro", "{\"push\":false}");
        assertThat(jdbc.sql("""
                SELECT string_agg(audience || ':' || granted, ',' ORDER BY id) FROM mkt_consent_event
                WHERE subject_hash = encode(sha256(convert_to('zangar-dev-salt:' || :s, 'UTF8')), 'hex')""")
                .param("s", s).query(String.class).single()).isEqualTo("CLIENT:true,PRO:true,CLIENT:false,PRO:false");
        // Each endpoint belongs to its own role, and only push exists outside the customer audience.
        mvc.perform(get(PRO).with(BookingApiTest.as(s, "consumer"))).andExpect(status().isForbidden());
        mvc.perform(get(BUSINESS).with(BookingApiTest.as(s, "pro"))).andExpect(status().isForbidden());
        mvc.perform(put(BUSINESS).with(BookingApiTest.as(s, "consumer")).contentType("application/json").content("{\"push\":true}"))
                .andExpect(status().isForbidden());
        mvc.perform(put(PRO).with(BookingApiTest.as(s, "pro")).contentType("application/json").content("{\"sms\":true}"))
                .andExpect(status().isBadRequest());
    }

    @Test void campaignReachesOnlyItsAudiencesAppAndOwnOptIn() throws Exception {
        UUID p = partner("shymkent");
        String opted = everyRole(p, "kk");
        String clientOnly = everyRole(p, "ru");
        grant(PRO, opted, "pro", "{\"push\":true,\"quietStartMinute\":0,\"quietEndMinute\":0,\"maxPerWeek\":7}");
        grant(BUSINESS, opted, "business", "{\"push\":true,\"quietStartMinute\":0,\"quietEndMinute\":0,\"maxPerWeek\":1}");
        grant(CLIENT, clientOnly, "consumer", "{\"push\":true,\"quietStartMinute\":0,\"quietEndMinute\":0}");
        String city = "{\"all\":[{\"field\":\"city\",\"op\":\"in\",\"value\":[\"shymkent\"]}]}";
        flag(true);
        try {
            UUID proCampaign = campaign("PRO", segment("PRO",
                    "{\"all\":[{\"field\":\"city\",\"op\":\"in\",\"value\":[\"shymkent\"]},{\"field\":\"status\",\"op\":\"in\",\"value\":[\"active\"]},"
                            + "{\"field\":\"direction\",\"op\":\"in\",\"value\":[\"home_services\"]}]}"));
            SENT.clear();
            dispatch(proCampaign, 200);
            assertThat(tokensOf(opted)).containsExactly(token("pro", opted));
            assertThat(tokensOf(clientOnly)).isEmpty();
            Sent sent = SENT.stream().filter(x -> x.token().equals(token("pro", opted))).findFirst().orElseThrow();
            assertThat(sent.data()).containsEntry("app", "pro").containsEntry("domain", "marketing")
                    .containsEntry("eventId", "campaign:" + proCampaign);
            assertThat(sent.content().title()).isEqualTo("Жаңалық");

            UUID businessSegment = segment("BUSINESS", city);
            SENT.clear();
            dispatch(campaign("BUSINESS", businessSegment), 200);
            assertThat(tokensOf(opted)).containsExactly(token("business", opted));
            assertThat(tokensOf(clientOnly)).isEmpty();
            // The weekly cap is the audience's own: Business is used up, Pro (cap 7) is not.
            SENT.clear();
            dispatch(campaign("BUSINESS", businessSegment), 200);
            assertThat(tokensOf(opted)).isEmpty();
            dispatch(campaign("PRO", segment("PRO", city)), 200);
            assertThat(tokensOf(opted)).containsExactly(token("pro", opted));

            // A campaign cannot use another audience's segment, and without recipients it is a customer campaign.
            dispatch(campaign(null, businessSegment), 409);
            dispatch(campaign("PRO", businessSegment), 409);

            // Switching all push off in the app, or withdrawing consent, stops marketing.
            jdbc.sql("INSERT INTO notification_preference(subject, app, push_enabled) VALUES (:s, 'pro', false)").param("s", opted).update();
            SENT.clear();
            dispatch(campaign("PRO", segment("PRO", city)), 200);
            assertThat(tokensOf(opted)).isEmpty();

            // The emergency stop blocks every audience.
            mvc.perform(post(CTL + "/emergency-stop/engage").with(BookingApiTest.control()).contentType("application/json")
                    .content("{\"reason\":\"test\"}")).andExpect(status().isOk());
            try {
                dispatch(campaign("BUSINESS", businessSegment), 409);
            } finally {
                mvc.perform(post(CTL + "/emergency-stop/release").with(BookingApiTest.control()).contentType("application/json")
                        .content("{\"reason\":\"test\"}")).andExpect(status().isOk());
            }
        } finally {
            flag(false);
        }
    }

    @Test void controlSeesCountsPerAudienceAndAnotherServiceCanFeedMembers() throws Exception {
        String rule = "{\"audience\":\"PRO\",\"rule\":{\"all\":[{\"field\":\"direction\",\"op\":\"in\",\"value\":[\"beauty\"]}]}}";
        for (int i = 0; i < 10; i++) {
            jdbc.sql("INSERT INTO mkt_audience_member (subject, audience, direction, city) VALUES (:s, 'PRO', 'beauty', 'almaty')")
                    .param("s", "beauty-" + UUID.randomUUID()).update();
        }
        JsonNode estimate = body(mvc.perform(post(CTL + "/segments/preview").with(BookingApiTest.control()).contentType("application/json")
                .content(rule)).andExpect(status().isOk()).andReturn());
        assertThat(estimate.get("size").asLong()).isGreaterThanOrEqualTo(10L);
        assertThat(estimate.get("pushReachable").isNull()).isTrue();
        JsonNode audiences = body(mvc.perform(get(CTL + "/audiences").with(BookingApiTest.control())).andExpect(status().isOk()).andReturn());
        assertThat(audiences).extracting(a -> a.get("audience").asString()).containsExactly("CLIENT", "PRO", "BUSINESS");
        assertThat(audiences.get(1).get("people").asLong()).isGreaterThanOrEqualTo(10L);
        mvc.perform(get(CTL + "/consent/stats?audience=BUSINESS").with(BookingApiTest.control())).andExpect(status().isOk());
        for (String bad : List.of("{\"audience\":\"PRO\",\"rule\":{\"all\":[{\"field\":\"role\",\"op\":\"in\",\"value\":[\"OWNER\"]}]}}",
                "{\"rule\":{\"all\":[{\"field\":\"status\",\"op\":\"in\",\"value\":[\"active\"]}]}}")) {
            mvc.perform(post(CTL + "/segments/preview").with(BookingApiTest.control()).contentType("application/json").content(bad))
                    .andExpect(status().isUnprocessableEntity());
        }
    }

    @Test void automationAddressesAccountAudiencesWithMatchingCampaignsOnly() throws Exception {
        for (String trigger : List.of("specialist_consented_no_jobs", "business_user_without_services")) {
            mvc.perform(post(CTL + "/automations/preview").with(BookingApiTest.control()).contentType("application/json")
                    .content("{\"definition\":{\"trigger\":\"" + trigger + "\",\"conditions\":{\"all\":[{\"field\":\"direction\",\"op\":\"in\",\"value\":[\"home_services\"]}]},"
                            + "\"action\":{\"type\":\"push\",\"campaignId\":\"" + UUID.randomUUID() + "\"}}}"))
                    .andExpect(status().isOk());
        }
    }

    private String beautyDevice(String subject, String app, int expected) throws Exception {
        String installation = UUID.randomUUID().toString();
        mvc.perform(put("/api/v1/notifications/devices")
                        .with(jwt().jwt(j -> j.subject(subject).claim("azp", "zangar-" + app)).authorities(new SimpleGrantedAuthority("ROLE_" + app)))
                        .contentType("application/json")
                        .content("{\"app\":\"" + app + "\",\"installationId\":\"" + installation
                                + "\",\"platform\":\"android\",\"token\":\"" + token(app, subject) + "\",\"locale\":\"kk\"}"))
                .andExpect(status().is(expected));
        return installation;
    }

    private long memberships(String subject) {
        return jdbc.sql("SELECT count(*) FROM mkt_audience_member WHERE subject = :s").param("s", subject).query(Long.class).single();
    }

    @Test void aBeautyMemberIsKeptOnlyWithConsentAndThenReceivesTheCampaign() throws Exception {
        String member = "beauty-only-" + UUID.randomUUID();
        String beauty = "{\"membership\":{\"direction\":\"beauty\",\"city\":\"almaty\"}}";

        grant(PRO, member, "pro", beauty);
        assertThat(memberships(member)).as("no consent, nothing stored").isZero();
        beautyDevice(member, "pro", 403);

        grant(PRO, member, "pro", "{\"push\":true,\"membership\":{\"direction\":\"beauty\",\"city\":\"almaty\"},\"maxPerWeek\":7,"
                + "\"quietStartMinute\":0,\"quietEndMinute\":0}");
        assertThat(memberships(member)).isEqualTo(1);
        assertThat(jdbc.sql("SELECT count(*) FROM mkt_audience_consent WHERE subject = :s AND audience <> 'PRO'")
                .param("s", member).query(Long.class).single()).isZero();
        beautyDevice(member, "pro", 204);
        beautyDevice(member, "business", 403);

        flag(true);
        UUID unknownHistory = campaign("PRO", segment("PRO", "{\"all\":[{\"field\":\"orders_completed\",\"op\":\"eq\",\"value\":0},"
                + "{\"field\":\"direction\",\"op\":\"in\",\"value\":[\"beauty\"]}]}"));
        dispatch(unknownHistory, 200);
        assertThat(tokensOf(member)).as("jobs of another service are unknown, not zero").isEmpty();
        UUID beautyOnly = campaign("PRO", segment("PRO", "{\"all\":[{\"field\":\"direction\",\"op\":\"in\",\"value\":[\"beauty\"]},"
                + "{\"field\":\"city\",\"op\":\"in\",\"value\":[\"almaty\"]}]}"));
        dispatch(beautyOnly, 200);
        assertThat(tokensOf(member)).containsExactly(token("pro", member));

        grant(PRO, member, "pro", "{\"push\":false}");
        assertThat(memberships(member)).isZero();
        flag(false);
    }

    @Test void onlyKnownDirectionsAndCityCodesAreAccepted() throws Exception {
        String s = "beauty-bad-" + UUID.randomUUID();
        for (String membership : List.of("{\"direction\":\"home_services\"}", "{\"direction\":\"beauty\",\"city\":\"Алматы, Абая 1\"}",
                "{\"city\":\"almaty\"}")) {
            mvc.perform(put(BUSINESS).with(BookingApiTest.as(s, "business")).contentType("application/json")
                    .content("{\"push\":true,\"membership\":" + membership + "}")).andExpect(status().isBadRequest());
        }
        assertThat(memberships(s)).isZero();
    }
}
