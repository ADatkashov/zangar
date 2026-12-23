package com.zangar.homeservices;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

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

/** Promo code card, edit and activation (085, 086) and banner carousel order (083). */
@SpringBootTest
@AutoConfigureMockMvc
class ControlPromoBannerEditTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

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

    private String bannerJson(int sort) {
        return "{\"titleRu\":\"Т\",\"titleKk\":\"Т\",\"titleEn\":\"T\",\"ctaRu\":\"О\",\"ctaKk\":\"О\",\"ctaEn\":\"O\",\"actionType\":\"catalog\",\"sortOrder\":" + sort + "}";
    }

    private String banner(int sort) throws Exception {
        return BookingApiTest.JSON.readTree(mvc.perform(post("/api/v1/control/banners").with(BookingApiTest.control()).contentType("application/json").content(bannerJson(sort)))
                .andExpect(status().isCreated()).andReturn().getResponse().getContentAsString()).get("id").asString();
    }

    @Test void bannerOrderIsSetInOneCallAndValidated() throws Exception {
        String a = banner(900), b = banner(901), c = banner(902);
        String url = "/api/v1/control/banners/order";
        mvc.perform(put(url).with(BookingApiTest.as("c", "consumer")).contentType("application/json").content("{\"ids\":[\"" + a + "\"]}")).andExpect(status().isForbidden());
        mvc.perform(put(url).with(BookingApiTest.control()).contentType("application/json").content("{\"ids\":[]}")).andExpect(status().isBadRequest());
        mvc.perform(put(url).with(BookingApiTest.control()).contentType("application/json").content("{\"ids\":[\"" + a + "\",\"" + a + "\"]}"))
                .andExpect(status().isUnprocessableEntity()).andExpect(jsonPath("$.code").value("duplicate_banner"));
        mvc.perform(put(url).with(BookingApiTest.control()).contentType("application/json").content("{\"ids\":[\"" + a + "\",\"" + UUID.randomUUID() + "\"]}"))
                .andExpect(status().isNotFound());
        mvc.perform(put(url).with(BookingApiTest.control()).contentType("application/json").content("{\"ids\":[\"" + c + "\",\"" + a + "\",\"" + b + "\"]}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.length()").value(3));
        for (var e : java.util.Map.of(c, 10, a, 20, b, 30).entrySet()) {
            assertThat(jdbc.sql("SELECT sort_order FROM home_banner WHERE id = :i").param("i", UUID.fromString(e.getKey())).query(Integer.class).single()).isEqualTo(e.getValue());
        }
        assertThat(jdbc.sql("SELECT count(*) FROM control_configuration_event WHERE action = 'banner.reorder' AND resource_id = :r").param("r", c).query(Long.class).single()).isEqualTo(1);
    }
}
