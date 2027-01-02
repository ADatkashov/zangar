package com.zangar.beauty;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.zangar.beauty.appointment.application.PendingExpiry;
import com.zangar.beauty.promo.application.PromoService;
import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.CompletableFuture;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.web.servlet.ResultActions;
import tools.jackson.databind.JsonNode;

/** Salon-funded promo codes from definition to the confirmed direct payment (ADR-025). */
class PromoApiTest extends BookingTestBase {
    @Autowired PromoService promos;
    @Autowired PendingExpiry expiry;

    private Salon salon;
    private String master;
    private String cut;

    @AfterEach
    void restoreFlag() {
        TestFeatureFlags.DISABLED.remove("beauty.promo_codes");
    }

    private void prepare() throws Exception {
        salon = salon("Promo salon");
        master = specialist(salon, "Master");
        cut = service(salon, "Cut", 5000, 30, 0);
    }

    private static String consumer() {
        return "c-" + UUID.randomUUID();
    }

    private ResultActions createCode(Salon owner, String code, String kind, long value, String extra) throws Exception {
        String body = "{\"code\":\"" + code + "\",\"kind\":\"" + kind + "\",\"value\":" + value + ",\"startsAt\":\""
                + OffsetDateTime.now().minusDays(1) + "\",\"endsAt\":\"" + OffsetDateTime.now().plusDays(30) + "\"" + extra + "}";
        return mvc.perform(post("/api/v1/partner/promo-codes").with(as(owner.biz(), "business"))
                .contentType("application/json").content(body));
    }

    private void code(String code, String kind, long value, String extra) throws Exception {
        createCode(salon, code, kind, value, extra).andExpect(status().isCreated());
    }

    private ResultActions apply(String client, String appointment, String code) throws Exception {
        return mvc.perform(put("/api/v1/consumer/appointments/" + appointment + "/promo").with(as(client, "consumer"))
                .contentType("application/json").content("{\"code\":\"" + code + "\"}"));
    }

    private void refused(ResultActions result, int httpStatus, String error) throws Exception {
        result.andExpect(status().is(httpStatus)).andExpect(jsonPath("$.code").value(error));
    }

    private JsonNode view(String client, String appointment) throws Exception {
        return ok(get("/api/v1/consumer/appointments/" + appointment).with(as(client, "consumer")));
    }

    private long promoColumn(String column, String code) {
        return jdbc.sql("SELECT " + column + " FROM beauty_promo_code WHERE code = :c").param("c", code)
                .query(Long.class).single();
    }

    private String visit(String client, String time) throws Exception {
        return book(client, cut, master, slot(time));
    }

    private void partnerAction(String appointment, String action) throws Exception {
        ok(post("/api/v1/partner/appointments/" + appointment + "/" + action).with(as(salon.biz(), "business")));
    }

    private ResultActions confirmPayment(String appointment, int amount) throws Exception {
        return mvc.perform(post("/api/v1/partner/appointments/" + appointment + "/payment/confirm")
                .with(as(salon.biz(), "business")).contentType("application/json")
                .content("{\"amountTenge\":" + amount + ",\"method\":\"cash\"}"));
    }

    @Test
    void theDiscountFollowsTheVisitToTheConfirmedPaymentAndTheReports() throws Exception {
        prepare();
        code("SPRING10", "percent", 10, ",\"budgetTenge\":1000");
        String client = consumer();
        JsonNode quote = ok(post("/api/v1/consumer/promo-quote").with(as(client, "consumer"))
                .contentType("application/json").content("{\"code\":\" spring10 \",\"serviceIds\":[\"" + cut + "\"]}"));
        assertThat(quote.get("discountTenge").asLong()).isEqualTo(500);
        assertThat(promoColumn("reserved_tenge", "SPRING10")).isZero();

        String id = visit(client, "10:00");
        apply(client, id, "spring10").andExpect(status().isOk()).andExpect(jsonPath("$.payableTenge").value(4500))
                .andExpect(jsonPath("$.businessFundedTenge").value(500)).andExpect(jsonPath("$.platformFundedTenge").value(0));
        apply(client, id, "SPRING10").andExpect(status().isOk());
        assertThat(promoColumn("reserved_tenge", "SPRING10")).isEqualTo(500);
        assertThat(view(client, id).get("payableTenge").asInt()).isEqualTo(4500);
        assertThat(view(client, id).get("priceFromTenge").asInt()).isEqualTo(5000);

        JsonNode atSalon = ok(get("/api/v1/partner/appointments/" + id).with(as(salon.biz(), "business")));
        assertThat(atSalon.get("promoCode").asString()).isEqualTo("SPRING10");
        assertThat(atSalon.get("discountTenge").asInt()).isEqualTo(500);

        for (String action : List.of("confirm", "start", "complete")) partnerAction(id, action);
        refused(confirmPayment(id, 5000), 409, "amount_mismatch");
        confirmPayment(id, 4500).andExpect(status().isOk()).andExpect(jsonPath("$.amountTenge").value(4500));
        confirmPayment(id, 4500).andExpect(status().isOk());

        assertThat(promoColumn("reserved_tenge", "SPRING10")).isZero();
        assertThat(promoColumn("spent_tenge", "SPRING10")).isEqualTo(500);
        assertThat(jdbc.sql("SELECT string_agg(kind || ':' || funding || ':' || amount_tenge, ',' ORDER BY l.id) "
                + "FROM beauty_promo_ledger l JOIN beauty_promo_redemption r ON r.id = l.redemption_id "
                + "WHERE r.appointment_id = CAST(:a AS uuid)").param("a", id).query(String.class).single())
                .isEqualTo("reserve:business:500,redeem:business:500");
        assertThatThrownBy(() -> jdbc.sql("UPDATE beauty_promo_ledger SET amount_tenge = 1").update())
                .hasMessageContaining("append-only");

        refused(apply(client, id, "SPRING10"), 409, "promo_order_paid");
        refused(mvc.perform(delete("/api/v1/consumer/appointments/" + id + "/promo").with(as(client, "consumer"))),
                409, "promo_order_paid");
        JsonNode report = ok(get("/api/v1/partner/reports/finance").with(as(salon.biz(), "business"))
                .param("from", futureDate().toString()).param("to", futureDate().toString()));
        assertThat(report.get("completedValueTenge").asLong()).isEqualTo(4500);

        promos.reverse(UUID.fromString(id));
        assertThat(promoColumn("spent_tenge", "SPRING10")).isZero();
    }

    @Test
    void removingAndClosingAVisitGiveTheCodeAndTheFullPriceBack() throws Exception {
        prepare();
        code("MINUS1000", "fixed", 1000, "");
        String client = consumer();
        String id = visit(client, "10:00");
        apply(client, id, "MINUS1000").andExpect(status().isOk());

        // A method already chosen follows what is due, both when the code is applied and removed.
        JsonNode chosen = ok(put("/api/v1/consumer/appointments/" + id + "/payment").with(as(client, "consumer"))
                .contentType("application/json").content("{\"method\":\"cash\"}"));
        assertThat(chosen.get("amountTenge").asInt()).isEqualTo(4000);
        mvc.perform(delete("/api/v1/consumer/appointments/" + id + "/promo").with(as(client, "consumer")))
                .andExpect(status().isNoContent());
        assertThat(ok(get("/api/v1/consumer/appointments/" + id + "/payment").with(as(client, "consumer")))
                .get("amountTenge").asInt()).isEqualTo(5000);
        assertThat(view(client, id).get("promoCode").isNull()).isTrue();

        apply(client, id, "MINUS1000").andExpect(status().isOk());
        assertThat(view(client, id).get("payableTenge").asInt()).isEqualTo(4000);
        ok(post("/api/v1/consumer/appointments/" + id + "/cancel").with(as(client, "consumer")));
        assertThat(promoColumn("reserved_tenge", "MINUS1000")).isZero();
        assertThat(view(client, id).get("payableTenge").asInt()).isEqualTo(5000);
        refused(apply(client, id, "MINUS1000"), 422, "promo_order_closed");

        String declined = visit(consumer(), "11:00");
        apply(jdbc.sql("SELECT consumer_subject FROM appointment_request WHERE id = CAST(:a AS uuid)")
                .param("a", declined).query(String.class).single(), declined, "MINUS1000").andExpect(status().isOk());
        partnerAction(declined, "decline");
        assertThat(promoColumn("reserved_tenge", "MINUS1000")).isZero();

        String late = consumer();
        String unanswered = visit(late, "12:00");
        apply(late, unanswered, "MINUS1000").andExpect(status().isOk());
        jdbc.sql("UPDATE appointment_request SET slot_start = now() - interval '1 hour', slot_end = now() "
                + "WHERE id = CAST(:a AS uuid)").param("a", unanswered).update();
        expiry.expire();
        assertThat(view(late, unanswered).get("status").asString()).isEqualTo("cancelled");
        assertThat(promoColumn("reserved_tenge", "MINUS1000")).isZero();
    }

    @Test
    void aClaimedPaymentKeepsItsAmount() throws Exception {
        prepare();
        code("LATER", "fixed", 500, "");
        String client = consumer();
        String id = visit(client, "10:00");
        for (String action : List.of("confirm", "start", "complete")) partnerAction(id, action);
        ok(put("/api/v1/consumer/appointments/" + id + "/payment").with(as(client, "consumer"))
                .contentType("application/json").content("{\"method\":\"cash\"}"));
        ok(post("/api/v1/consumer/appointments/" + id + "/payment/claim").with(as(client, "consumer")));
        refused(apply(client, id, "LATER"), 409, "promo_payment_pending");
    }

    @Test
    void limitsAudienceAndPeriodAreEnforced() throws Exception {
        prepare();
        code("ONCE", "fixed", 500, "");
        code("FIRST", "fixed", 500, ",\"audienceRule\":\"first_order\"");
        code("REPEAT", "fixed", 500, ",\"audienceRule\":\"repeat_order\"");
        code("BIG", "fixed", 500, ",\"minOrderTenge\":6000");
        code("ONETOTAL", "fixed", 500, ",\"totalLimit\":1");
        code("TINY", "fixed", 500, ",\"budgetTenge\":400");
        code("CAPPED", "percent", 50, ",\"maxDiscountTenge\":700");
        String client = consumer();
        String first = visit(client, "09:00");
        refused(apply(client, first, "REPEAT"), 422, "promo_not_repeat_order");
        refused(apply(client, first, "BIG"), 422, "promo_min_order");
        refused(apply(client, first, "TINY"), 422, "promo_budget_exhausted");
        refused(apply(client, first, "NOPE"), 422, "promo_not_found");
        apply(client, first, "ONCE").andExpect(status().isOk());
        refused(apply(client, first, "CAPPED"), 409, "promo_already_applied");

        String second = visit(client, "10:00");
        refused(apply(client, second, "ONCE"), 422, "promo_user_limit_reached");
        refused(apply(client, second, "FIRST"), 422, "promo_not_first_order");
        apply(client, second, "CAPPED").andExpect(status().isOk()).andExpect(jsonPath("$.discountTenge").value(700));

        String other = consumer();
        String third = visit(other, "11:00");
        refused(apply(consumer(), third, "ONCE"), 404, "appointment_not_found");
        apply(other, third, "ONETOTAL").andExpect(status().isOk());
        String fourthClient = consumer();
        refused(apply(fourthClient, visit(fourthClient, "12:00"), "ONETOTAL"), 422, "promo_limit_reached");

        jdbc.sql("UPDATE beauty_promo_code SET ends_at = now() - interval '1 second' WHERE code = 'FIRST'").update();
        String fresh = consumer();
        String fifth = visit(fresh, "13:00");
        refused(apply(fresh, fifth, "FIRST"), 422, "promo_expired");
    }

    @Test
    void aFromPriceIsOnlyQuotedAndAnotherSalonsCodeIsUnknown() throws Exception {
        prepare();
        code("MINE", "fixed", 500, "");
        String fromService = ok(post("/api/v1/partner/services").with(as(salon.biz(), "business"))
                .contentType("application/json").content("{\"categoryId\":\"" + BARBER + "\",\"titleRu\":\"Colour\","
                        + "\"priceType\":\"from\",\"priceFromTenge\":9000,\"durationMinutes\":60,\"bufferMinutes\":0,"
                        + "\"active\":true}")).get("id").asString();
        String client = consumer();
        mvc.perform(post("/api/v1/consumer/promo-quote").with(as(client, "consumer")).contentType("application/json")
                        .content("{\"code\":\"MINE\",\"serviceIds\":[\"" + fromService + "\"]}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.indicative").value(true));
        refused(apply(client, book(client, fromService, master, slot("09:00")), "MINE"), 422, "promo_price_not_fixed");

        Salon stranger = salon("Stranger");
        specialist(stranger, "Other");
        String strangeService = service(stranger, "Cut", 5000, 30, 0);
        refused(apply(client, book(client, strangeService, null, slot("14:00")), "MINE"), 422, "promo_not_found");
        // The same text is free for the other salon, which neither sees nor deactivates this one's code.
        createCode(stranger, "MINE", "fixed", 100, "").andExpect(status().isCreated());
        refused(createCode(salon, "mine", "fixed", 100, ""), 409, "promo_code_exists");
        String mine = jdbc.sql("SELECT id FROM beauty_promo_code WHERE value = 500").query(UUID.class).single().toString();
        refused(mvc.perform(post("/api/v1/partner/promo-codes/" + mine + "/deactivate").with(as(stranger.biz(), "business"))),
                404, "promo_not_found");
        assertThat(ok(get("/api/v1/partner/promo-codes").with(as(stranger.biz(), "business"))).get("items")).hasSize(1);
        ok(post("/api/v1/partner/promo-codes/" + mine + "/deactivate").with(as(salon.biz(), "business")));
        String next = consumer();
        refused(apply(next, visit(next, "15:00"), "MINE"), 422, "promo_inactive");
    }

    @Test
    void onlyBusinessFundingAndSensibleDefinitionsAreAccepted() throws Exception {
        prepare();
        refused(createCode(salon, "ZAN", "fixed", 100, ",\"funding\":\"zangar\""), 422, "funding_unavailable");
        refused(createCode(salon, "SHARE", "fixed", 100, ",\"funding\":\"shared\""), 422, "funding_unavailable");
        refused(createCode(salon, "HUGE", "percent", 101, ""), 422, "invalid_promo");
        refused(createCode(salon, "x", "fixed", 100, ""), 422, "invalid_promo");
        code("OK1", "fixed", 100, ",\"funding\":\"business\"");
        assertThatThrownBy(() -> jdbc.sql("UPDATE beauty_promo_code SET funding = 'zangar', platform_share_bps = 10000")
                .update()).hasMessageContaining("beauty_promo_zangar_funding_disabled");
        mvc.perform(post("/api/v1/partner/promo-codes").with(as(consumer(), "consumer")).contentType("application/json")
                .content("{\"code\":\"NOPE\",\"kind\":\"fixed\",\"value\":1,\"startsAt\":\"2027-01-01T00:00:00Z\",\"endsAt\":\"2027-02-01T00:00:00Z\"}"))
                .andExpect(status().isForbidden());
    }

    @Test
    void theFlagStopsNewUseButKeepsWhatWasApplied() throws Exception {
        prepare();
        code("KEEP", "fixed", 500, "");
        String client = consumer();
        String id = visit(client, "10:00");
        apply(client, id, "KEEP").andExpect(status().isOk());

        TestFeatureFlags.DISABLED.add("beauty.promo_codes");
        assertThat(ok(get("/api/v1/consumer/promo-availability").with(as(client, "consumer"))).get("enabled").asBoolean())
                .isFalse();
        assertThat(ok(get("/api/v1/partner/promo-codes").with(as(salon.biz(), "business"))).get("enabled").asBoolean())
                .isFalse();
        refused(createCode(salon, "NEW1", "fixed", 1, ""), 403, "feature_disabled");
        refused(apply(client, visit(client, "11:00"), "KEEP"), 403, "feature_disabled");
        assertThat(view(client, id).get("payableTenge").asInt()).isEqualTo(4500);
        mvc.perform(delete("/api/v1/consumer/appointments/" + id + "/promo").with(as(client, "consumer")))
                .andExpect(status().isNoContent());
    }

    @Test
    void repeatedWrongCodesAreRateLimited() throws Exception {
        prepare();
        String client = consumer();
        String id = visit(client, "10:00");
        for (int attempt = 0; attempt < 10; attempt++) {
            refused(apply(client, id, "GUESS" + attempt), 422, "promo_not_found");
        }
        refused(apply(client, id, "GUESS"), 429, "promo_rate_limited");
    }

    @Test
    void concurrentClientsCannotExceedTheTotalLimit() throws Exception {
        prepare();
        code("RACE", "fixed", 500, ",\"totalLimit\":1");
        List<String[]> visits = new ArrayList<>();
        for (String time : List.of("09:00", "10:00", "11:00", "12:00")) {
            String client = consumer();
            visits.add(new String[] {client, visit(client, time)});
        }
        var results = visits.stream().map(v -> CompletableFuture.supplyAsync(() -> {
            try {
                return apply(v[0], v[1], "RACE").andReturn().getResponse().getStatus();
            } catch (Exception e) {
                throw new IllegalStateException(e);
            }
        })).toList();
        assertThat(results.stream().map(CompletableFuture::join).filter(s -> s == 200).count()).isEqualTo(1);
        assertThat(promoColumn("reserved_tenge", "RACE")).isEqualTo(500);
    }
}
