package com.zangar.homeservices;

import java.sql.DriverManager;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;

/** A long history must never push current work out of the specialist's job list. */
@SpringBootTest
@AutoConfigureMockMvc
class ProJobListApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;

    @Test
    void currentWorkSurvivesALongHistory() throws Exception {
        var job = new JobFlow(mvc).jobAtArrived(1);
        try (var c = DriverManager.getConnection(dbUrl(), dbUser(), dbPassword()); var s = c.prepareStatement("""
                INSERT INTO booking_request
                SELECT (jsonb_populate_record(NULL::booking_request, to_jsonb(b) || jsonb_build_object(
                    'id', gen_random_uuid(), 'status', 'completed', 'order_number', 'H' || g || '-' || left(b.id::text, 8),
                    'idempotency_key', 'history-' || g, 'slot_start', b.slot_start - make_interval(days => g + 1)))).*
                FROM booking_request b, generate_series(1, 205) g WHERE b.id = ?""")) {
            s.setObject(1, job.id());
            assertEquals(205, s.executeUpdate());
        }

        var list = BookingApiTest.JSON.readTree(mvc.perform(get("/api/v1/pro/jobs").with(BookingApiTest.as(job.pro(), "pro")))
                .andReturn().getResponse().getContentAsString());

        assertEquals(200, list.size());
        assertEquals(job.id().toString(), list.get(199).get("id").asString(), "the current job stays listed, in slot order");
        assertTrue(list.get(0).get("slot").asString().compareTo(list.get(1).get("slot").asString()) < 0);
    }
}
