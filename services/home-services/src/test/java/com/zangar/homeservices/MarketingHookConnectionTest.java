package com.zangar.homeservices;

import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/**
 * Marketing side effects of an order use the order's own connection: with a pool of one, an event written by a second
 * transaction after commit would wait for itself and be dropped. A failing event still never undoes the order change.
 */
@SpringBootTest
@AutoConfigureMockMvc
@TestPropertySource(properties = "spring.datasource.hikari.maximum-pool-size=1")
class MarketingHookConnectionTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    private UUID cancelledOrder(int day) throws Exception {
        JobFlow.Job j = new JobFlow(mvc).jobAtArrived(day);
        mvc.perform(post("/api/v1/control/booking-requests/" + j.id() + "/cancel").with(BookingApiTest.control())
                .header("Idempotency-Key", "hook-cancel-" + j.id()).contentType("application/json").content("{\"category\":\"other\",\"reason\":\"Duplicate order\"}")).andExpect(status().isOk());
        return UUID.fromString(String.valueOf(j.id()));
    }

    private long events(UUID order) {
        return jdbc.sql("SELECT count(*) FROM mkt_event WHERE dedupe_key = :k").param("k", "booking-cancelled:" + order)
                .query(Long.class).single();
    }

    @Test void theEventIsRecordedWhenTheRequestHoldsTheOnlyConnection() throws Exception {
        assertThat(events(cancelledOrder(20))).isEqualTo(1L);
    }

    @Test void aFailingEventIsRolledBackAloneAndTheOrderStaysCancelled() throws Exception {
        jdbc.sql("ALTER TABLE mkt_event ADD CONSTRAINT test_reject CHECK (name <> 'booking_cancelled') NOT VALID").update();
        try {
            UUID order = cancelledOrder(21);
            assertThat(events(order)).isZero();
            assertThat(jdbc.sql("SELECT status FROM booking_request WHERE id = :o").param("o", order).query(String.class).single())
                    .isEqualTo("cancelled");
        } finally {
            jdbc.sql("ALTER TABLE mkt_event DROP CONSTRAINT test_reject").update();
        }
    }
}
