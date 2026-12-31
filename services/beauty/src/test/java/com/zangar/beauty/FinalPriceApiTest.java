package com.zangar.beauty;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import org.junit.jupiter.api.Test;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import tools.jackson.databind.JsonNode;

/** A "from" price: what is due rises only to an amount the salon proposed and the client accepted. */
class FinalPriceApiTest extends BookingTestBase {

    private record Visit(Salon salon, String id) {}

    private Visit visit(String priceType) throws Exception {
        Salon salon = salon("Colour");
        String master = specialist(salon, "Ada");
        String service = ok(post("/api/v1/partner/services").with(as(salon.biz(), "business"))
                .contentType("application/json").content("{\"categoryId\":\"" + BARBER + "\",\"titleRu\":\"Colour\","
                        + "\"priceType\":\"" + priceType + "\",\"priceFromTenge\":5000,\"durationMinutes\":60,"
                        + "\"bufferMinutes\":0,\"active\":true}")).get("id").asString();
        String id = book("consumer-1", service, master, slot("fixed".equals(priceType) ? "10:00" : "12:00"));
        drive(salon, id, "confirm", "start");
        return new Visit(salon, id);
    }

    private MockHttpServletRequestBuilder propose(Visit visit, int amount) {
        return post("/api/v1/partner/appointments/" + visit.id() + "/final-price")
                .with(as(visit.salon().biz(), "business")).contentType("application/json")
                .content("{\"amountTenge\":" + amount + "}");
    }

    private MockHttpServletRequestBuilder answer(Visit visit, String consumer, String decision, int amount) {
        return post("/api/v1/consumer/appointments/" + visit.id() + "/final-price/" + decision)
                .with(as(consumer, "consumer")).contentType("application/json")
                .content("{\"amountTenge\":" + amount + "}");
    }

    private MockHttpServletRequestBuilder confirmPaid(Visit visit, int amount) {
        return post("/api/v1/partner/appointments/" + visit.id() + "/payment/confirm")
                .with(as(visit.salon().biz(), "business")).contentType("application/json")
                .content("{\"amountTenge\":" + amount + ",\"method\":\"cash\"}");
    }

    @Test
    void onlyAnAcceptedAmountBecomesDue() throws Exception {
        Visit visit = visit("from");
        ok(put("/api/v1/consumer/appointments/" + visit.id() + "/payment").with(as("consumer-1", "consumer"))
                .contentType("application/json").content("{\"method\":\"cash\"}"));

        JsonNode proposed = ok(propose(visit, 8000));
        assertThat(proposed.get("amountTenge").asInt()).isEqualTo(5000);
        assertThat(proposed.get("finalPriceStatus").asString()).isEqualTo("proposed");
        ok(propose(visit, 8000));
        mvc.perform(confirmPaid(visit, 8000)).andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("amount_mismatch"));

        mvc.perform(answer(visit, "consumer-2", "accept", 8000)).andExpect(status().isNotFound());
        mvc.perform(answer(visit, "consumer-1", "accept", 7000)).andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("price_changed"));
        ok(answer(visit, "consumer-1", "decline", 8000));
        mvc.perform(answer(visit, "consumer-1", "accept", 8000)).andExpect(status().isConflict());

        ok(propose(visit, 7500));
        JsonNode accepted = ok(answer(visit, "consumer-1", "accept", 7500));
        assertThat(accepted.get("amountTenge").asInt()).isEqualTo(7500);
        ok(answer(visit, "consumer-1", "accept", 7500));
        mvc.perform(get("/api/v1/consumer/appointments/" + visit.id()).with(as("consumer-1", "consumer")))
                .andExpect(jsonPath("$.priceFromTenge").value(5000))
                .andExpect(jsonPath("$.finalPriceTenge").value(7500))
                .andExpect(jsonPath("$.payableTenge").value(7500));

        // Neither a newer proposal nor its refusal takes back the agreed amount.
        assertThat(ok(propose(visit, 9000)).get("amountTenge").asInt()).isEqualTo(7500);
        assertThat(ok(answer(visit, "consumer-1", "decline", 9000)).get("amountTenge").asInt()).isEqualTo(7500);
        ok(propose(visit, 9500));

        // The visit completes with a proposal unanswered, and no increase can be agreed afterwards.
        drive(visit.salon(), visit.id(), "complete");
        mvc.perform(answer(visit, "consumer-1", "accept", 9500)).andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("invalid_state"));
        mvc.perform(propose(visit, 9900)).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("invalid_state"));
        mvc.perform(get("/api/v1/consumer/appointments/" + visit.id()).with(as("consumer-1", "consumer")))
                .andExpect(jsonPath("$.agreedPriceTenge").value(7500))
                .andExpect(jsonPath("$.payableTenge").value(7500));
        ok(confirmPaid(visit, 7500));
    }

    @Test
    void fixedPricesAndLowerAmountsAreRefused() throws Exception {
        mvc.perform(propose(visit("fixed"), 8000)).andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("price_fixed"));
        mvc.perform(propose(visit("from"), 4000)).andExpect(status().isUnprocessableEntity())
                .andExpect(jsonPath("$.code").value("final_price_too_low"));
    }
}
