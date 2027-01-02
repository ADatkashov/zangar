package com.zangar.homeservices;

import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import tools.jackson.databind.ObjectMapper;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** Notifications come only from other people's real status changes on the customer's own requests; read state is stored server-side. */
@SpringBootTest
@AutoConfigureMockMvc
class NotificationApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    static final ObjectMapper JSON = new ObjectMapper();

    private String partner() throws Exception {
        String sub = "biz-" + UUID.randomUUID().toString().substring(0, 12);
        mvc.perform(post("/api/v1/control/partners").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"name\":\"Master " + sub + "\",\"memberSubject\":\"" + sub + "\"}")).andExpect(status().isCreated());
        // Bookable slots need an available specialist (B10 availability).
        mvc.perform(post("/api/v1/partner/specialists").with(BookingApiTest.as(sub, "business")).contentType("application/json")
                .content("{\"name\":\"Мастер " + sub + "\"}")).andExpect(status().isCreated());
        return sub;
    }

    private UUID offer(String business) throws Exception {
        MvcResult r = mvc.perform(post("/api/v1/partner/services").with(BookingApiTest.as(business, "business")).contentType("application/json")
                .content("""
                        {"city":"almaty","title":"Электрик","summary":"Электрик на дом","categoryId":"3f1c0001-0000-4000-8000-000000000001","priceFrom":8000,"masterName":"Ерлан",
                         "included":["Выезд"],"workStart":"09:00","workEnd":"13:00","slotMinutes":60,"rating":4.8,"reviews":12}"""))
                .andExpect(status().isCreated()).andReturn();
        return UUID.fromString(JSON.readTree(r.getResponse().getContentAsString()).get("id").asString());
    }

    private UUID book(String consumer, UUID offer, int day) throws Exception {
        MvcResult r = mvc.perform(post("/api/v1/booking-requests").with(BookingApiTest.as(consumer, "consumer")).header("Idempotency-Key", "k-" + UUID.randomUUID())
                .contentType("application/json").content("""
                        {"serviceId":"%s","slot":"%s","street":"ул. Абая 10","apartment":"25"}""".formatted(offer, BookingApiTest.slot(day, 10))))
                .andExpect(status().isCreated()).andReturn();
        return UUID.fromString(JSON.readTree(r.getResponse().getContentAsString()).get("id").asString());
    }

    @Test void ownActionsAreNotNotificationsPartnerDecisionsAre_readStateIsServerSide() throws Exception {
        String biz = partner();
        UUID offer = offer(biz);
        String me = "c-" + UUID.randomUUID().toString().substring(0, 12), other = "c-" + UUID.randomUUID().toString().substring(0, 12);
        UUID mine = book(me, offer, 3);
        UUID theirs = book(other, offer, 4);
        // Creating a request is the customer's own action: nothing to be told about.
        mvc.perform(get("/api/v1/me/notifications").with(BookingApiTest.as(me, "consumer"))).andExpect(status().isOk())
                .andExpect(jsonPath("$.unread").value(0)).andExpect(jsonPath("$.items.length()").value(0));
        mvc.perform(post("/api/v1/partner/booking-requests/" + mine + "/confirm").with(BookingApiTest.as(biz, "business"))).andExpect(status().isOk());
        mvc.perform(post("/api/v1/partner/booking-requests/" + theirs + "/decline").with(BookingApiTest.as(biz, "business"))).andExpect(status().isOk());
        mvc.perform(get("/api/v1/me/notifications").with(BookingApiTest.as(me, "consumer"))).andExpect(status().isOk())
                .andExpect(jsonPath("$.unread").value(1)).andExpect(jsonPath("$.items.length()").value(1))
                .andExpect(jsonPath("$.items[0].bookingId").value(mine.toString())).andExpect(jsonPath("$.items[0].status").value("confirmed"))
                .andExpect(jsonPath("$.items[0].serviceTitle").value("Электрик")).andExpect(jsonPath("$.items[0].read").value(false))
                .andExpect(jsonPath("$.items[0].actorSubject").doesNotExist());
        // The other customer only sees their own request's decision.
        mvc.perform(get("/api/v1/me/notifications").with(BookingApiTest.as(other, "consumer"))).andExpect(jsonPath("$.items.length()").value(1))
                .andExpect(jsonPath("$.items[0].bookingId").value(theirs.toString())).andExpect(jsonPath("$.items[0].status").value("declined"));
        // Read state: idempotent, survives a new session, and a later change is unread again.
        for (int i = 0; i < 2; i++) mvc.perform(post("/api/v1/me/notifications/read").with(BookingApiTest.as(me, "consumer"))).andExpect(status().isNoContent());
        mvc.perform(get("/api/v1/me/notifications").with(BookingApiTest.as(me, "consumer"))).andExpect(jsonPath("$.unread").value(0)).andExpect(jsonPath("$.items[0].read").value(true));
        mvc.perform(post("/api/v1/partner/booking-requests/" + mine + "/cancel").with(BookingApiTest.as(biz, "business")));
        mvc.perform(get("/api/v1/me/notifications").with(BookingApiTest.as(me, "consumer"))).andExpect(status().isOk());
        mvc.perform(get("/api/v1/me/notifications").with(BookingApiTest.as(other, "consumer"))).andExpect(jsonPath("$.unread").value(1));
    }

    @Test void rolesAndAuthentication() throws Exception {
        for (String role : List.of("business", "pro", "control")) {
            mvc.perform(get("/api/v1/me/notifications").with(BookingApiTest.as("x-" + role, role))).andExpect(status().isForbidden());
            mvc.perform(post("/api/v1/me/notifications/read").with(BookingApiTest.as("x-" + role, role))).andExpect(status().isForbidden());
        }
        mvc.perform(get("/api/v1/me/notifications")).andExpect(status().isUnauthorized());
    }

    @Test void partnerAndProFeedsAreScopedToTheirOwnWork() throws Exception {
        JobFlow flow = new JobFlow(mvc);
        JobFlow.Job j = flow.jobAtArrived(5);
        JobFlow.Job other = flow.jobAtArrived(6);
        // Business: the customer's new request is news; its own confirm/assign are not. The other partner sees only its own request.
        mvc.perform(get("/api/v1/partner/notifications").with(BookingApiTest.as(j.business(), "business"))).andExpect(status().isOk())
                .andExpect(jsonPath("$.unread").value(org.hamcrest.Matchers.greaterThanOrEqualTo(1)))
                .andExpect(jsonPath("$.items[?(@.bookingId=='" + j.id() + "' && @.action=='create')]").isNotEmpty())
                .andExpect(jsonPath("$.items[?(@.bookingId=='" + other.id() + "')]").isEmpty())
                .andExpect(jsonPath("$.items[?(@.action=='confirm')]").isEmpty());
        // Pro: the assignment by the business is news; its own accept/depart/arrive are not.
        mvc.perform(get("/api/v1/pro/notifications").with(BookingApiTest.as(j.pro(), "pro"))).andExpect(status().isOk())
                .andExpect(jsonPath("$.unread").value(1)).andExpect(jsonPath("$.items.length()").value(1))
                .andExpect(jsonPath("$.items[0].bookingId").value(j.id().toString())).andExpect(jsonPath("$.items[0].status").value("assigned"))
                .andExpect(jsonPath("$.items[0].orderNumber").isNotEmpty())
                .andExpect(jsonPath("$.items[0].street").isNotEmpty())
                .andExpect(jsonPath("$.items[0].detail").isNotEmpty());
        for (int i = 0; i < 2; i++) mvc.perform(post("/api/v1/pro/notifications/read").with(BookingApiTest.as(j.pro(), "pro"))).andExpect(status().isNoContent());
        mvc.perform(get("/api/v1/pro/notifications").with(BookingApiTest.as(j.pro(), "pro"))).andExpect(jsonPath("$.unread").value(0)).andExpect(jsonPath("$.items[0].read").value(true));
        // The customer's later action reaches both working roles again.
        flow.finish(j);
        mvc.perform(post("/api/v1/booking-requests/" + j.id() + "/confirm-completion").with(BookingApiTest.as(j.client(), "consumer"))).andExpect(status().isOk());
        mvc.perform(get("/api/v1/partner/notifications").with(BookingApiTest.as(j.business(), "business")))
                .andExpect(jsonPath("$.items[?(@.bookingId=='" + j.id() + "' && @.action=='completion_confirmed')]").isNotEmpty());
        mvc.perform(get("/api/v1/pro/notifications").with(BookingApiTest.as(j.pro(), "pro"))).andExpect(jsonPath("$.unread").value(2))
                .andExpect(jsonPath("$.items[0].action").value("completion_confirmed"))
                .andExpect(jsonPath("$.items[1].action").value("estimate_approved"));
    }

    @Test void workingRoleFeedsRequireTheirRoleAndALinkedAccount() throws Exception {
        for (String path : List.of("/api/v1/partner/notifications", "/api/v1/pro/notifications")) {
            mvc.perform(get(path)).andExpect(status().isUnauthorized());
            mvc.perform(get(path).with(BookingApiTest.as("x-consumer", "consumer"))).andExpect(status().isForbidden());
            mvc.perform(post(path + "/read").with(BookingApiTest.as("x-control", "control"))).andExpect(status().isForbidden());
        }
        mvc.perform(get("/api/v1/partner/notifications").with(BookingApiTest.as("unlinked-biz", "business"))).andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/pro/notifications").with(BookingApiTest.as("unlinked-pro", "pro"))).andExpect(status().isForbidden());
    }

    private static org.springframework.test.web.servlet.request.RequestPostProcessor client(String user) {
        return org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt()
                .jwt(j -> j.subject(user).claim("azp","zangar-client"))
                .authorities(new org.springframework.security.core.authority.SimpleGrantedAuthority("ROLE_consumer"));
    }

    @Autowired org.springframework.jdbc.core.simple.JdbcClient db;

    @Test void registersAnIosDeviceAndRejectsOtherPlatforms() throws Exception {
        UUID installation = UUID.randomUUID();
        String owner = UUID.randomUUID().toString();
        String body = """
                {"app":"client","platform":"%s","installationId":"%s","locale":"ru","token":"%s"}
                """;
        for (String platform : List.of("android","ios","web")) {
            mvc.perform(org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put("/api/v1/notifications/devices")
                            .with(client(owner)).contentType("application/json")
                            .content(body.formatted(platform,installation,UUID.randomUUID())))
                    .andExpect("web".equals(platform) ? status().isBadRequest() : status().isNoContent());
        }
        org.assertj.core.api.Assertions.assertThat(db.sql("SELECT platform FROM notification_device WHERE installation_id=?")
                .param(installation).query(String.class).single()).isEqualTo("ios");
    }

    @Test void rotateRebindAndRevokeOnlyOwnInstallation() throws Exception {
        UUID installation = UUID.randomUUID();
        String a = UUID.randomUUID().toString(), b = UUID.randomUUID().toString();
        String path = "/api/v1/notifications/devices";
        String body = """
                {"app":"client","platform":"android","installationId":"%s","locale":"kk","token":"%s"}
                """;
        mvc.perform(org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put(path).contentType("application/json").content(body.formatted(installation,a)))
                .andExpect(status().isUnauthorized());
        mvc.perform(org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put(path).with(client(a)).contentType("application/json").content(body.formatted(installation,a).replace("client","control")))
                .andExpect(status().isForbidden());
        for (String owner : List.of(a,a,b)) {
            String token = UUID.randomUUID().toString();
            mvc.perform(org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put(path).with(client(owner)).contentType("application/json").content(body.formatted(installation,token)))
                    .andExpect(status().isNoContent());
            org.assertj.core.api.Assertions.assertThat(db.sql("SELECT count(*) FROM notification_device WHERE installation_id=? AND subject=? AND token=?")
                    .params(installation,owner,token).query(Long.class).single()).isEqualTo(1L);
        }
        for (String owner : List.of(a,b)) {
            mvc.perform(org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete(path).with(client(owner)).param("app","client").param("installationId",installation.toString()))
                    .andExpect(status().isNoContent());
            org.assertj.core.api.Assertions.assertThat(db.sql("SELECT count(*) FROM notification_device WHERE installation_id=?")
                    .param(installation).query(Long.class).single()).isEqualTo(owner.equals(a) ? 1L : 0L);
        }
        String prefs = "/api/v1/notifications/preferences?app=client";
        mvc.perform(org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put(prefs).with(client(a)).contentType("application/json").content("{\"pushEnabled\":false}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.pushEnabled").value(false));
        mvc.perform(get(prefs).with(client(b))).andExpect(jsonPath("$.pushEnabled").value(true))
                .andExpect(jsonPath("$.hideDetails").value(false));
        // Partial update: hideDetails alone must not re-enable push.
        mvc.perform(org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put(prefs).with(client(a)).contentType("application/json").content("{\"hideDetails\":true}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.pushEnabled").value(false)).andExpect(jsonPath("$.hideDetails").value(true));
        mvc.perform(org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put(prefs).with(client(a)).contentType("application/json").content("{\"remindersEnabled\":false}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.remindersEnabled").value(false))
                .andExpect(jsonPath("$.ordersEnabled").value(true)).andExpect(jsonPath("$.supportEnabled").value(true))
                .andExpect(jsonPath("$.hideDetails").value(true));
        mvc.perform(get(prefs).with(client(b))).andExpect(jsonPath("$.remindersEnabled").value(true));
        mvc.perform(org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put(prefs).with(client(a)).contentType("application/json").content("{}"))
                .andExpect(status().isBadRequest());
    }
}
