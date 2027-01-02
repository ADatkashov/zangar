package com.zangar.homeservices;

import java.time.OffsetDateTime;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import tools.jackson.databind.JsonNode;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** Promo code card, edit and activation (085, 086). */
@SpringBootTest
@AutoConfigureMockMvc
class ControlPromoBannerEditTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) {
        props(r);
        // BookingApiTest.control() is the operator "ctl"; catalog, zone and promo writes need CATALOG_WRITE (ADR-016).
        r.add("zangar.control.bootstrap-super-admins", () -> "ctl");
    }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    @org.junit.jupiter.api.BeforeEach void promosWithZangarMoney() {
        promoFlags(jdbc, true);
    }

    private static final String PROMOS = "/api/v1/control/marketing/promos";

    private JsonNode createPromo(String code) throws Exception {
        OffsetDateTime now = OffsetDateTime.now();
        return BookingApiTest.JSON.readTree(mvc.perform(post(PROMOS).with(BookingApiTest.control()).contentType("application/json")
                .content("{\"code\":\"" + code + "\",\"kind\":\"percent\",\"value\":10,\"totalLimit\":5,\"budgetTenge\":100000,\"startsAt\":\"" + now.minusHours(1)
                        + "\",\"endsAt\":\"" + now.plusDays(1) + "\"}")).andExpect(status().isCreated()).andReturn().getResponse().getContentAsString());
    }

    private String edit(String kind, int value, int totalLimit, long budget, OffsetDateTime starts, OffsetDateTime ends) {
        return "{\"kind\":\"" + kind + "\",\"value\":" + value + ",\"totalLimit\":" + totalLimit + ",\"perUserLimit\":2,\"budgetTenge\":" + budget
                + ",\"minOrderTenge\":1000,\"maxDiscountTenge\":5000,\"startsAt\":\"" + starts + "\",\"endsAt\":\"" + ends + "\"}";
    }

    @Test void promoIsReadEditedFrozenAfterUseAndReactivated() throws Exception {
        String code = "E" + BookingApiTest.uid().replace("-", "").toUpperCase();
        JsonNode p = createPromo(code);
        UUID id = UUID.fromString(p.get("id").asString());
        OffsetDateTime starts = OffsetDateTime.parse(p.get("startsAt").asString());
        OffsetDateTime ends = OffsetDateTime.now().plusDays(3);

        mvc.perform(get(PROMOS + "/" + id).with(BookingApiTest.control())).andExpect(status().isOk()).andExpect(jsonPath("$.code").value(code));
        mvc.perform(get(PROMOS + "/" + UUID.randomUUID()).with(BookingApiTest.control())).andExpect(status().isNotFound());
        mvc.perform(get(PROMOS + "/" + id).with(BookingApiTest.as("c", "consumer"))).andExpect(status().isForbidden());

        mvc.perform(put(PROMOS + "/" + id).with(BookingApiTest.control()).contentType("application/json").content(edit("percent", 15, 8, 200000, starts, ends)))
                .andExpect(status().isOk()).andExpect(jsonPath("$.value").value(15)).andExpect(jsonPath("$.totalLimit").value(8))
                .andExpect(jsonPath("$.minOrderTenge").value(1000)).andExpect(jsonPath("$.code").value(code));
        mvc.perform(put(PROMOS + "/" + id).with(BookingApiTest.control()).contentType("application/json").content(edit("percent", 150, 8, 200000, starts, ends)))
                .andExpect(status().isUnprocessableEntity()).andExpect(jsonPath("$.code").value("invalid_promo"));
        mvc.perform(put(PROMOS + "/" + id).with(BookingApiTest.control()).contentType("application/json").content(edit("percent", 15, 8, 200000, ends, starts)))
                .andExpect(status().isUnprocessableEntity()).andExpect(jsonPath("$.code").value("invalid_period"));
        mvc.perform(put(PROMOS + "/" + UUID.randomUUID()).with(BookingApiTest.control()).contentType("application/json").content(edit("percent", 15, 8, 200000, starts, ends)))
                .andExpect(status().isNotFound());

        // one redemption freezes the discount definition and sets floors for limit and budget
        UUID partner = UUID.randomUUID();
        jdbc.sql("INSERT INTO partner(id, name) VALUES (:id, 'PE')").param("id", partner).update();
        UUID offer = UUID.randomUUID();
        jdbc.sql("INSERT INTO service_offer(id, partner_id, city, title, summary, price_from, master_name, price_type) VALUES (:id, :p, 'pe-city', 'T', 'S', 20000, 'M', 'fixed')")
                .param("id", offer).param("p", partner).update();
        UUID order = UUID.randomUUID();
        jdbc.sql("INSERT INTO booking_request(id, offer_id, partner_id, consumer_subject, slot_start, street, apartment, status, idempotency_key, price_type, price_from)"
                + " VALUES (:id, :o, :p, 'pe-user', now() + interval '2 days', 's', '1', 'confirmed', :k, 'fixed', 20000)")
                .param("id", order).param("o", offer).param("p", partner).param("k", "k-" + order).update();
        jdbc.sql("INSERT INTO mkt_promo_redemption(id, promo_id, order_id, consumer_subject, status, order_amount_tenge, discount_tenge, platform_funded_tenge, partner_funded_tenge)"
                + " VALUES (:id, :p, :o, 'pe-user', 'redeemed', 20000, 3000, 3000, 0)").param("id", UUID.randomUUID()).param("p", id).param("o", order).update();
        jdbc.sql("UPDATE mkt_promo_code SET spent_tenge = 3000 WHERE id = :id").param("id", id).update();
        mvc.perform(put(PROMOS + "/" + id).with(BookingApiTest.control()).contentType("application/json").content(edit("percent", 20, 8, 200000, starts, ends)))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("promo_locked"));
        mvc.perform(put(PROMOS + "/" + id).with(BookingApiTest.control()).contentType("application/json").content(edit("percent", 15, 8, 2000, starts, ends)))
                .andExpect(status().isUnprocessableEntity()).andExpect(jsonPath("$.code").value("budget_below_usage"));
        mvc.perform(put(PROMOS + "/" + id).with(BookingApiTest.control()).contentType("application/json").content(edit("percent", 15, 12, 300000, starts, ends.plusDays(5))))
                .andExpect(status().isOk()).andExpect(jsonPath("$.totalLimit").value(12)).andExpect(jsonPath("$.budgetTenge").value(300000));

        // deactivate -> edit refused -> activate (period still running)
        mvc.perform(post(PROMOS + "/" + id + "/deactivate").with(BookingApiTest.control())).andExpect(status().isOk()).andExpect(jsonPath("$.active").value(false));
        mvc.perform(put(PROMOS + "/" + id).with(BookingApiTest.control()).contentType("application/json").content(edit("percent", 15, 12, 300000, starts, ends)))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("promo_inactive"));
        mvc.perform(post(PROMOS + "/" + id + "/activate").with(BookingApiTest.control())).andExpect(status().isOk()).andExpect(jsonPath("$.active").value(true));
        mvc.perform(post(PROMOS + "/" + id + "/activate").with(BookingApiTest.control())).andExpect(status().isOk());
        jdbc.sql("UPDATE mkt_promo_code SET active = false, ends_at = starts_at + interval '1 minute' WHERE id = :id").param("id", id).update();
        mvc.perform(post(PROMOS + "/" + id + "/activate").with(BookingApiTest.control())).andExpect(status().isUnprocessableEntity())
                .andExpect(jsonPath("$.code").value("promo_expired"));
        assertThat(jdbc.sql("SELECT count(*) FROM control_configuration_event WHERE resource_id = :r AND action IN ('marketing.promo.update','marketing.promo.activate')")
                .param("r", id.toString()).query(Long.class).single()).isEqualTo(4); // two edits, two activations
    }
}
