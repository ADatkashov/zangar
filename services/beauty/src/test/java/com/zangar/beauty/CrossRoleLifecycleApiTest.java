package com.zangar.beauty;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.sun.net.httpserver.HttpServer;
import java.io.IOException;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import tools.jackson.databind.JsonNode;

/**
 * One booking followed through every app: guest, client, salon, specialist and platform control. After each step
 * every role's view must agree, and nobody outside the booking may see or move it.
 */
class CrossRoleLifecycleApiTest extends BookingTestBase {
    private static final String CLIENT = "lifecycle-client";
    private static final String STRANGER = "lifecycle-stranger";
    private static final String PRO = "lifecycle-pro";
    private static final String FOREIGN_PRO = "lifecycle-foreign-pro";
    private static final HttpServer IDENTITY = identity();

    private static HttpServer identity() {
        try {
            HttpServer server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
            server.createContext("/userinfo", exchange -> {
                byte[] body = ("{\"sub\":\"" + CLIENT + "\",\"given_name\":\"Aru\",\"family_name\":\"Sen\","
                        + "\"phone_number\":\"+77011234567\",\"phone_number_verified\":true}")
                        .getBytes(StandardCharsets.UTF_8);
                exchange.sendResponseHeaders(200, body.length);
                exchange.getResponseBody().write(body);
                exchange.close();
            });
            server.start();
            return server;
        } catch (IOException e) {
            throw new IllegalStateException(e);
        }
    }

    @DynamicPropertySource
    static void userinfo(DynamicPropertyRegistry r) {
        r.add("zangar.client-contact.userinfo-url",
                () -> "http://127.0.0.1:" + IDENTITY.getAddress().getPort() + "/userinfo");
    }

    private Salon salon;
    private Salon foreign;
    private String id;

    @Test
    void oneBookingStaysConsistentForEveryRoleFromGuestToControl() throws Exception {
        salon = salon("Fade");
        foreign = salon("Rival");
        String master = specialist(salon, "Ada");
        String rivalMaster = specialist(foreign, "Rex");
        String cut = service(salon, "Cut", 5000, 60, 15);
        service(foreign, "Rival cut", 4000, 60, 0);
        link(salon, master, PRO);
        link(foreign, rivalMaster, FOREIGN_PRO);
        String when = slot("10:00");

        guestBrowses(master, cut);
        mvc.perform(post("/api/v1/consumer/appointments").header("Idempotency-Key", "guest-key-1")
                        .contentType("application/json").content(bookingJson(cut, null, when)))
                .andExpect(status().isUnauthorized());
        assertThat(count("appointment_request")).isZero();

        // Client books "any master".
        JsonNode created = body(mvc.perform(post("/api/v1/consumer/appointments")
                        .with(jwt().jwt(j -> j.subject(CLIENT).claim("scope", "openid zangar-profile zangar-phone"))
                                .authorities(new SimpleGrantedAuthority("ROLE_consumer")))
                        .header("Idempotency-Key", "lifecycle-key-1").contentType("application/json")
                        .content(bookingJson(cut, null, when)))
                .andExpect(status().isCreated()).andReturn());
        id = created.get("id").asString();
        assertThat(created.get("priceFromTenge").asInt()).isEqualTo(5000);
        assertViews("pending", "not_selected", false);
        assertOutsidersDenied();
        assertContactOnlyOnSalonSide(false);
        assertThat(unread("/api/v1/partner/notifications", salon.biz(), "business")).isEqualTo(1);

        // Nothing but the salon's answer may move an unanswered request on.
        refused(partnerAction("assign").contentType("application/json").content("{\"specialistId\":\"" + master + "\"}"));
        refused(partnerAction("start"));
        refused(partnerAction("complete"));
        refused(clientAction("confirm-completion"));
        refused(clientAction("review").contentType("application/json").content("{\"rating\":5}"));
        assertViews("pending", "not_selected", false);

        ok(partnerAction("confirm"));
        assertViews("confirmed", "not_selected", false);
        mvc.perform(proAction("accept", PRO)).andExpect(status().isNotFound());

        // A salon cannot assign a rival's specialist.
        mvc.perform(partnerAction("assign").contentType("application/json")
                        .content("{\"specialistId\":\"" + rivalMaster + "\"}"))
                .andExpect(status().is4xxClientError());
        assertViews("confirmed", "not_selected", false);
        ok(partnerAction("assign").contentType("application/json").content("{\"specialistId\":\"" + master + "\"}"));
        assertViews("assigned", "not_selected", true);
        assertOutsidersDenied();
        assertContactOnlyOnSalonSide(true);

        refused(proAction("start", PRO));
        ok(proAction("accept", PRO));
        assertViews("accepted", "not_selected", true);
        ok(proAction("start", PRO));
        assertViews("in_progress", "not_selected", true);
        refused(clientAction("cancel"));
        refused(partnerAction("cancel"));
        refused(clientAction("confirm-completion"));
        ok(proAction("complete", PRO));
        assertViews("completed", "not_selected", true);
        assertThat(unread("/api/v1/me/notifications", CLIENT, "consumer")).isPositive();

        mvc.perform(post("/api/v1/consumer/appointments/" + id + "/confirm-completion").with(as(STRANGER, "consumer")))
                .andExpect(status().isNotFound());
        ok(clientAction("confirm-completion"));
        assertViews("completed", "not_selected", true);
        assertThat(ok(get("/api/v1/control/appointments/" + id).with(control()))
                .at("/appointment/completionConfirmedAt").isNull()).isFalse();

        payDirectly();
        reviewIsPublicOnlyThroughControl();
        controlSeesTheWholeHistory();
    }

    /** A claim is the client's word; only the salon's confirmation makes a visit paid. */
    private void payDirectly() throws Exception {
        String client = "/api/v1/consumer/appointments/" + id + "/payment";
        String partner = "/api/v1/partner/appointments/" + id + "/payment";

        ok(put(client).with(as(CLIENT, "consumer")).contentType("application/json").content("{\"method\":\"transfer\"}"));
        assertPayment("created", false);
        assertViews("completed", "created", true);

        ok(post(client + "/claim").with(as(CLIENT, "consumer")));
        assertPayment("processing", false);
        assertViews("completed", "processing", true);

        mvc.perform(get(client).with(as(STRANGER, "consumer"))).andExpect(status().isNotFound());
        mvc.perform(post(client + "/claim").with(as(STRANGER, "consumer"))).andExpect(status().isNotFound());
        mvc.perform(get(partner).with(as(foreign.biz(), "business"))).andExpect(status().isNotFound());
        mvc.perform(confirm(partner, foreign.biz())).andExpect(status().isNotFound());
        mvc.perform(confirm(partner, PRO)).andExpect(status().isForbidden()); // business role, but no salon
        mvc.perform(post(partner + "/confirm").with(as(CLIENT, "consumer")).contentType("application/json")
                .content("{\"amountTenge\":5000}")).andExpect(status().isForbidden());
        mvc.perform(post(partner + "/confirm").with(as(PRO, "pro")).contentType("application/json")
                .content("{\"amountTenge\":5000}")).andExpect(status().isForbidden());
        assertPayment("processing", false);

        ok(confirm(partner, salon.biz()));
        assertPayment("succeeded", true);
        assertViews("completed", "succeeded", true);
        assertThat(jdbc.sql("SELECT commission_tenge FROM appointment_payment").query(Integer.class).single()).isZero();
        assertThat(jdbc.sql("SELECT actor_role || ':' || action FROM appointment_payment_event ORDER BY id")
                .query(String.class).list())
                .containsExactly("consumer:method_selected", "consumer:claimed", "business:confirmed");
    }

    private MockHttpServletRequestBuilder confirm(String partnerPath, String subject) {
        return post(partnerPath + "/confirm").with(as(subject, "business")).contentType("application/json")
                .content("{\"amountTenge\":5000}");
    }

    private void assertPayment(String expected, boolean confirmed) throws Exception {
        for (var request : List.of(
                get("/api/v1/consumer/appointments/" + id + "/payment").with(as(CLIENT, "consumer")),
                get("/api/v1/partner/appointments/" + id + "/payment").with(as(salon.biz(), "business")))) {
            JsonNode payment = ok(request);
            assertThat(payment.get("status").asString()).isEqualTo(expected);
            assertThat(payment.get("confirmedAt").isNull()).isEqualTo(!confirmed);
            assertThat(payment.get("commissionTenge").asInt()).isZero();
            assertThat(payment.get("amountTenge").asInt()).isEqualTo(5000);
        }
    }

    private void reviewIsPublicOnlyThroughControl() throws Exception {
        mvc.perform(post("/api/v1/consumer/appointments/" + id + "/review").with(as(STRANGER, "consumer"))
                .contentType("application/json").content("{\"rating\":1}")).andExpect(status().isNotFound());
        String reviewId = body(mvc.perform(clientAction("review").contentType("application/json")
                        .content("{\"rating\":4,\"comment\":\"Neat work\"}"))
                .andExpect(status().isCreated()).andReturn()).get("id").asString();
        String publication = "/api/v1/control/reviews/" + reviewId + "/publication";

        assertPublicReviews(0);
        for (var caller : List.of(as(CLIENT, "consumer"), as(salon.biz(), "business"), as(PRO, "pro"),
                as("ctl-1", "control"))) { // control role without the Control audience
            mvc.perform(put(publication).with(caller).contentType("application/json").content("{\"published\":true}"))
                    .andExpect(status().isForbidden());
        }
        assertPublicReviews(0);
        mvc.perform(get("/api/v1/partner/appointments/" + id + "/review").with(as(foreign.biz(), "business")))
                .andExpect(status().isNotFound());
        assertThat(ok(get("/api/v1/pro/reviews").with(as(FOREIGN_PRO, "pro")))).isEmpty();
        assertThat(ok(get("/api/v1/pro/reviews").with(as(PRO, "pro"))).get(0).get("published").asBoolean()).isFalse();

        ok(put(publication).with(control()).contentType("application/json").content("{\"published\":true}"));
        assertPublicReviews(1);
        assertThat(ok(get("/api/v1/consumer/appointments/" + id + "/review").with(as(CLIENT, "consumer")))
                .get("published").asBoolean()).isTrue();
        assertThat(ok(get("/api/v1/partner/appointments/" + id + "/review").with(as(salon.biz(), "business")))
                .get("published").asBoolean()).isTrue();
        assertThat(ok(get("/api/v1/public/salons/" + salon.id() + "/reviews")).toString())
                .doesNotContain(CLIENT).doesNotContain("Aru");

        ok(put(publication).with(control()).contentType("application/json").content("{\"published\":false}"));
        assertPublicReviews(0);
    }

    private void assertPublicReviews(int expected) throws Exception {
        JsonNode reviews = ok(get("/api/v1/public/salons/" + salon.id() + "/reviews"));
        assertThat(reviews.get("total").asInt()).isEqualTo(expected);
        assertThat(reviews.get("items")).hasSize(expected);
        assertThat(ok(get("/api/v1/public/salons/" + salon.id())).at("/salon/ratingCount").asInt()).isEqualTo(expected);
    }

    private void controlSeesTheWholeHistory() throws Exception {
        JsonNode detail = ok(get("/api/v1/control/appointments/" + id).with(control()));
        List<String> history = detail.get("history").valueStream()
                .map(e -> e.get("actorRole").asString() + ":" + e.get("action").asString() + ":"
                        + (e.get("fromStatus").isNull() ? "-" : e.get("fromStatus").asString()) + ">"
                        + e.get("toStatus").asString())
                .toList();
        assertThat(history).containsExactly(
                "consumer:create:->pending",
                "business:confirm:pending>confirmed",
                "business:assign:confirmed>assigned",
                "pro:accept:assigned>accepted",
                "pro:start:accepted>in_progress",
                "pro:complete:in_progress>completed");
        assertThat(detail.toString()).doesNotContain(CLIENT).doesNotContain(PRO).doesNotContain(salon.biz())
                .doesNotContain("Aru").doesNotContain("*** 45 67");
        mvc.perform(get("/api/v1/control/appointments/" + id).with(as(salon.biz(), "business")))
                .andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/control/appointments/" + id)
                        .with(jwt().jwt(j -> j.subject("not-an-operator").audience(List.of("zangar-api", "zangar-control-api")))
                                .authorities(new SimpleGrantedAuthority("ROLE_control"))))
                .andExpect(status().isForbidden());
    }

    private void guestBrowses(String master, String cut) throws Exception {
        assertThat(ok(get("/api/v1/public/categories"))).isNotEmpty();
        assertThat(ok(get("/api/v1/public/salons?city=almaty")).get("items").valueStream()
                .map(s -> s.get("id").asString())).contains(salon.id(), foreign.id());
        JsonNode detail = ok(get("/api/v1/public/salons/" + salon.id()));
        assertThat(detail.get("services").valueStream().map(s -> s.get("id").asString())).containsExactly(cut);
        assertThat(detail.get("specialists").valueStream().map(s -> s.get("id").asString())).containsExactly(master);
        assertThat(detail.toString()).doesNotContain(salon.biz()).doesNotContain(PRO);
        String query = "?serviceIds=" + cut;
        assertThat(ok(get("/api/v1/public/salons/" + salon.id() + "/specialists" + query))).hasSize(1);
        assertThat(ok(get("/api/v1/public/salons/" + salon.id() + "/slots" + query + "&date=" + futureDate())))
                .isNotEmpty();
    }

    private void link(Salon owner, String specialistId, String subject) throws Exception {
        String code = ok(post("/api/v1/partner/specialists/" + specialistId + "/invite").with(as(owner.biz(), "business")))
                .get("code").asString();
        ok(post("/api/v1/pro/invite/accept").with(as(subject, "pro")).contentType("application/json")
                .content("{\"code\":\"" + code + "\"}"));
    }

    /** Client, salon and control always see the visit; the specialist only once it is assigned to them. */
    private void assertViews(String expected, String payment, boolean assigned) throws Exception {
        List<JsonNode> views = new ArrayList<>();
        views.add(ok(get("/api/v1/consumer/appointments/" + id).with(as(CLIENT, "consumer"))));
        views.add(only(ok(get("/api/v1/consumer/appointments").with(as(CLIENT, "consumer")))));
        views.add(ok(get("/api/v1/partner/appointments/" + id).with(as(salon.biz(), "business"))));
        views.add(only(ok(get("/api/v1/partner/appointments?status=" + expected).with(as(salon.biz(), "business")))));
        views.add(ok(get("/api/v1/control/appointments/" + id).with(control())).get("appointment"));
        views.add(only(ok(get("/api/v1/control/appointments?status=" + expected).with(control())).get("items")));
        if (assigned) {
            views.add(ok(get("/api/v1/pro/appointments/" + id).with(as(PRO, "pro"))));
            views.add(only(ok(get("/api/v1/pro/appointments").with(as(PRO, "pro")))));
        } else {
            mvc.perform(get("/api/v1/pro/appointments/" + id).with(as(PRO, "pro"))).andExpect(status().isNotFound());
            assertThat(ok(get("/api/v1/pro/appointments").with(as(PRO, "pro")))).isEmpty();
        }
        int version = views.get(0).get("version").asInt();
        for (JsonNode view : views) {
            assertThat(view.get("id").asString()).isEqualTo(id);
            assertThat(view.get("status").asString()).isEqualTo(expected);
            assertThat(view.get("paymentStatus").asString()).isEqualTo(payment);
            assertThat(view.get("version").asInt()).isEqualTo(version);
            assertThat(view.get("specialistId").isNull()).isEqualTo(!assigned);
            assertThat(view.get("confirmedAt").isNull()).isEqualTo("pending".equals(expected));
            assertThat(view.get("assignedAt").isNull()).isEqualTo(!assigned);
        }
    }

    private static JsonNode only(JsonNode list) {
        assertThat(list).hasSize(1);
        return list.get(0);
    }

    private void assertContactOnlyOnSalonSide(boolean assigned) throws Exception {
        List<MockHttpServletRequestBuilder> salonSide = new ArrayList<>();
        salonSide.add(get("/api/v1/partner/appointments/" + id).with(as(salon.biz(), "business")));
        if (assigned) salonSide.add(get("/api/v1/pro/appointments/" + id).with(as(PRO, "pro")));
        for (var request : salonSide) {
            JsonNode view = ok(request);
            assertThat(view.get("clientName").asString()).isEqualTo("Aru Sen");
            assertThat(view.get("clientPhoneMasked").asString()).isEqualTo("+7 *** *** 45 67");
        }
        assertThat(ok(get("/api/v1/control/appointments/" + id).with(control())).toString()).doesNotContain("Aru");
    }

    private void assertOutsidersDenied() throws Exception {
        String consumer = "/api/v1/consumer/appointments/" + id;
        String partner = "/api/v1/partner/appointments/" + id;
        for (var request : List.of(
                get(consumer).with(as(STRANGER, "consumer")),
                post(consumer + "/cancel").with(as(STRANGER, "consumer")),
                get(partner).with(as(foreign.biz(), "business")),
                post(partner + "/confirm").with(as(foreign.biz(), "business")),
                post(partner + "/cancel").with(as(foreign.biz(), "business")),
                get("/api/v1/pro/appointments/" + id).with(as(FOREIGN_PRO, "pro")),
                proAction("accept", FOREIGN_PRO),
                proAction("start", FOREIGN_PRO))) {
            mvc.perform(request).andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("appointment_not_found"));
        }
        assertThat(ok(get("/api/v1/consumer/appointments").with(as(STRANGER, "consumer")))).isEmpty();
        assertThat(ok(get("/api/v1/partner/appointments").with(as(foreign.biz(), "business")))).isEmpty();
        assertThat(ok(get("/api/v1/pro/appointments").with(as(FOREIGN_PRO, "pro")))).isEmpty();
        mvc.perform(post(partner + "/confirm").with(as(CLIENT, "consumer"))).andExpect(status().isForbidden());
        mvc.perform(post(consumer + "/cancel").with(as(salon.biz(), "business"))).andExpect(status().isForbidden());
    }

    @Test
    void aDecliningSpecialistHandsTheVisitBackToTheSalon() throws Exception {
        salon = salon("Fade");
        String master = specialist(salon, "Ada");
        String second = specialist(salon, "Bea");
        String cut = service(salon, "Cut", 5000, 60, 15);
        link(salon, master, PRO);
        id = book(CLIENT, cut, master, slot("10:00"));
        ok(partnerAction("confirm"));
        ok(proAction("accept", PRO));

        JsonNode declined = ok(proAction("decline", PRO));

        assertThat(declined.get("status").asString()).isEqualTo("confirmed");
        assertThat(declined.get("specialistId").isNull()).isTrue();
        assertThat(declined.get("clientName").isNull()).isTrue();
        assertThat(declined.get("clientPhoneMasked").isNull()).isTrue();
        mvc.perform(get("/api/v1/pro/appointments/" + id).with(as(PRO, "pro"))).andExpect(status().isNotFound());
        assertThat(ok(get("/api/v1/me/notifications").with(as(CLIENT, "consumer"))).toString())
                .doesNotContain("\"decline\"");
        ok(partnerAction("assign").contentType("application/json").content("{\"specialistId\":\"" + second + "\"}"));
        // The declined visit no longer occupies the first specialist's calendar.
        book("lifecycle-other", cut, master, slot("10:00"));
    }

    @Test
    void movingAConfirmedVisitToASpecialistAssignsIt() throws Exception {
        salon = salon("Fade");
        String master = specialist(salon, "Ada");
        String cut = service(salon, "Cut", 5000, 60, 15);
        link(salon, master, PRO);
        id = book(CLIENT, cut, null, slot("10:00"));
        ok(partnerAction("confirm"));

        JsonNode moved = ok(partnerAction("reschedule").contentType("application/json")
                .content("{\"slotStart\":\"" + slot("12:00") + "\",\"specialistId\":\"" + master + "\"}"));

        assertThat(moved.get("status").asString()).isEqualTo("assigned");
        assertThat(only(ok(get("/api/v1/pro/appointments").with(as(PRO, "pro")))).get("status").asString())
                .isEqualTo("assigned");
        ok(proAction("accept", PRO));
    }

    private void refused(MockHttpServletRequestBuilder request) throws Exception {
        mvc.perform(request).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("invalid_state"));
    }

    private MockHttpServletRequestBuilder clientAction(String action) {
        return post("/api/v1/consumer/appointments/" + id + "/" + action).with(as(CLIENT, "consumer"));
    }

    private MockHttpServletRequestBuilder partnerAction(String action) {
        return post("/api/v1/partner/appointments/" + id + "/" + action).with(as(salon.biz(), "business"));
    }

    private MockHttpServletRequestBuilder proAction(String action, String subject) {
        return post("/api/v1/pro/appointments/" + id + "/" + action).with(as(subject, "pro"));
    }

    private long unread(String path, String subject, String role) throws Exception {
        return ok(get(path).with(as(subject, role))).get("unread").asLong();
    }

    private long count(String table) {
        return jdbc.sql("SELECT count(*) FROM " + table).query(Long.class).single();
    }
}
