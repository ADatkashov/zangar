package com.zangar.homeservices;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;

/** Paged Control order list with filters, client identity and the server-side problem flag (036-038). */
@SpringBootTest
@AutoConfigureMockMvc
class ControlOrderListApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    @Test void pagesFiltersAndFlagsProblemOrders() throws Exception {
        JobFlow.Job j = new JobFlow(mvc).jobAtArrived(27);
        String number = jdbc.sql("SELECT order_number FROM booking_request WHERE id = :b").param("b", j.id()).query(String.class).single();
        jdbc.sql("INSERT INTO user_profile(subject, display_name) VALUES (:s, 'Айгуль К.') ON CONFLICT (subject) DO UPDATE SET display_name = 'Айгуль К.'")
                .param("s", j.client()).update();
        mvc.perform(get("/api/v1/control/orders").with(BookingApiTest.control()).param("q", number))
                .andExpect(status().isOk()).andExpect(jsonPath("$.total").value(1)).andExpect(jsonPath("$.page").value(1))
                .andExpect(jsonPath("$.items[0].clientName").value("Айгуль К.")).andExpect(jsonPath("$.items[0].clientSubject").value(j.client()))
                .andExpect(jsonPath("$.items[0].problem").value(false)).andExpect(jsonPath("$.items[0].status").value("arrived"));
        mvc.perform(get("/api/v1/control/orders").with(BookingApiTest.control()).param("q", "Айгуль К.").param("city", "jobflow-city").param("status", "arrived"))
                .andExpect(jsonPath("$.items[?(@.id=='" + j.id() + "')]").isNotEmpty());
        mvc.perform(get("/api/v1/control/orders").with(BookingApiTest.control()).param("q", number).param("problem", "true"))
                .andExpect(jsonPath("$.total").value(0));

        jdbc.sql("INSERT INTO dispute(id, booking_id, consumer_subject, reason, description) VALUES (:id, :b, :c, 'quality', 'x')")
                .param("id", UUID.randomUUID()).param("b", j.id()).param("c", j.client()).update();
        mvc.perform(get("/api/v1/control/orders").with(BookingApiTest.control()).param("q", number).param("problem", "true"))
                .andExpect(jsonPath("$.total").value(1)).andExpect(jsonPath("$.items[0].problemReason").value("dispute"))
                .andExpect(jsonPath("$.problems").value(1));
        mvc.perform(get("/api/v1/control/orders").with(BookingApiTest.control()).param("size", "1").param("page", "2"))
                .andExpect(jsonPath("$.items.length()").value(1)).andExpect(jsonPath("$.size").value(1));
        mvc.perform(get("/api/v1/control/orders").with(BookingApiTest.control()).param("status", "bogus")).andExpect(status().isBadRequest());
        mvc.perform(get("/api/v1/control/orders").with(BookingApiTest.control()).param("size", "101")).andExpect(status().isBadRequest());
        mvc.perform(get("/api/v1/control/orders").with(BookingApiTest.control()).param("page", "0")).andExpect(status().isBadRequest());
        mvc.perform(get("/api/v1/control/orders").with(BookingApiTest.as("biz", "business"))).andExpect(status().isForbidden());
    }

    @Test void countsEveryTabAndGatesAndAuditsDetails() throws Exception {
        JobFlow.Job j = new JobFlow(mvc).jobAtArrived(28);
        String number = jdbc.sql("SELECT order_number FROM booking_request WHERE id = :b").param("b", j.id()).query(String.class).single();
        jdbc.sql("UPDATE booking_request SET note = 'Протекает кран' WHERE id = :b").param("b", j.id()).update();
        mvc.perform(get("/api/v1/control/orders").with(BookingApiTest.control()).param("q", number).param("status", "completed"))
                .andExpect(jsonPath("$.total").value(0)).andExpect(jsonPath("$.summary.all").value(1))
                .andExpect(jsonPath("$.summary.inWork").value(1)).andExpect(jsonPath("$.summary.completed").value(0));
        mvc.perform(get("/api/v1/control/orders").with(BookingApiTest.control()).param("q", number).param("group", "in_work"))
                .andExpect(jsonPath("$.total").value(1)).andExpect(jsonPath("$.items[0].specialistReviews").value(0));
        mvc.perform(get("/api/v1/control/orders").with(BookingApiTest.control()).param("group", "bogus")).andExpect(status().isBadRequest());

        String path = "/api/v1/control/orders/" + j.id() + "/details";
        mvc.perform(get(path).with(BookingApiTest.as("no-role-" + BookingApiTest.uid(), "control"))).andExpect(status().isForbidden());
        String support = "support-" + BookingApiTest.uid();
        jdbc.sql("INSERT INTO control_operator (subject, display_name, role, invited_by) VALUES (:s, 'Seed', 'support', 'seed')").param("s", support).update();
        mvc.perform(get(path).with(OperatorRbacTest.operator(support))).andExpect(status().isOk())
                .andExpect(jsonPath("$.note").value("Протекает кран")).andExpect(jsonPath("$.clientSubject").value(j.client()));
        org.assertj.core.api.Assertions.assertThat(jdbc.sql("SELECT count(*) FROM control_configuration_event WHERE action = 'order_details_read' AND actor_subject = :s AND resource_id = :r")
                .param("s", support).param("r", j.id().toString()).query(Long.class).single()).isEqualTo(1L);
        mvc.perform(get("/api/v1/control/orders/" + UUID.randomUUID() + "/details").with(OperatorRbacTest.operator(support))).andExpect(status().isNotFound());
    }
}
