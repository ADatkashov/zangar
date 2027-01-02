package com.zangar.beauty;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.List;
import org.junit.jupiter.api.Test;
import tools.jackson.databind.JsonNode;

/** Lists never hide new visits behind old history, and can be paged by date range. */
class AppointmentListApiTest extends BookingTestBase {

    /** Inserts finished history directly: the API cannot book the past. */
    private void history(Salon salon, String service, String specialist, int visits) {
        jdbc.sql("""
                        INSERT INTO appointment_request (id, service_id, partner_id, specialist_id, consumer_subject,
                            service_title_ru, partner_name, city, price_type, price_from_tenge, currency,
                            duration_minutes, slot_start, slot_end, status, idempotency_key)
                        SELECT gen_random_uuid(), CAST(:service AS uuid), CAST(:partner AS uuid), CAST(:specialist AS uuid),
                               'old-' || n, 'Cut', 'Salon', 'almaty', 'fixed', 1000, 'KZT', 60,
                               now() - n * interval '1 day', now() - n * interval '1 day' + interval '1 hour',
                               'completed', 'history-' || n
                        FROM generate_series(1, :visits) n
                        """)
                .param("service", service).param("partner", salon.id()).param("specialist", specialist)
                .param("visits", visits).update();
    }

    private List<String> ids(JsonNode list) {
        return list.valueStream().map(item -> item.get("id").asString()).toList();
    }

    @Test
    void anUpcomingVisitStaysVisibleBehindMoreThanTwoHundredOldOnes() throws Exception {
        Salon salon = salon("Busy");
        String master = specialist(salon, "Ada");
        String service = service(salon, "Cut", 5000, 60, 0);
        history(salon, service, master, 205);
        String upcoming = book("client-1", service, master, slot("12:00"));
        ok(org.springframework.test.web.servlet.request.MockMvcRequestBuilders
                .post("/api/v1/partner/appointments/" + upcoming + "/confirm").with(as(salon.biz(), "business")));
        jdbc.sql("UPDATE specialist SET subject = 'pro-list' WHERE id = CAST(:id AS uuid)").param("id", master).update();

        for (var request : List.of(get("/api/v1/partner/appointments").with(as(salon.biz(), "business")),
                get("/api/v1/pro/appointments").with(as("pro-list", "pro")))) {
            var response = mvc.perform(request).andExpect(status().isOk())
                    .andExpect(header().string("X-Has-Next", "true")).andReturn();
            List<String> newest = ids(body(response));
            assertThat(newest).hasSize(200);
            assertThat(newest.getLast()).isEqualTo(upcoming);
        }

        JsonNode older = ok(get("/api/v1/partner/appointments?page=1").with(as(salon.biz(), "business")));
        assertThat(older).hasSize(6);
    }

    @Test
    void dateRangeAndPagesRunForwardFromTheStartDate() throws Exception {
        Salon salon = salon("Range");
        String master = specialist(salon, "Ada");
        String service = service(salon, "Cut", 5000, 60, 0);
        history(salon, service, master, 3);
        String first = book("client-1", service, master, slot("10:00"));
        String second = book("client-1", service, master, slot("12:00"));

        JsonNode page = ok(get("/api/v1/partner/appointments?size=1&from=" + futureDate())
                .with(as(salon.biz(), "business")));
        assertThat(ids(page)).containsExactly(first);
        assertThat(ids(ok(get("/api/v1/partner/appointments?size=1&page=1&from=" + futureDate())
                .with(as(salon.biz(), "business"))))).containsExactly(second);
        assertThat(ok(get("/api/v1/partner/appointments?to=" + futureDate().minusDays(3))
                .with(as(salon.biz(), "business")))).hasSize(3);
        assertThat(ids(ok(get("/api/v1/consumer/appointments?from=" + futureDate()).with(as("client-1", "consumer")))))
                .containsExactly(second, first);

        for (String bad : List.of("size=0", "size=201", "page=-1", "from=2030-01-02&to=2030-01-01")) {
            mvc.perform(get("/api/v1/partner/appointments?" + bad).with(as(salon.biz(), "business")))
                    .andExpect(status().isBadRequest());
        }
    }
}
