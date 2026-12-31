package com.zangar.homeservices;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import tools.jackson.databind.ObjectMapper;

/** Control operations that hand out access (a company, a specialist account) leave a record of who did it. */
@SpringBootTest
@AutoConfigureMockMvc
class ControlAccessAuditApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient db;
    static final ObjectMapper JSON = new ObjectMapper();

    @Test
    void grantingAccessIsRecordedWithTheOperator() throws Exception {
        String suffix = UUID.randomUUID().toString().substring(0, 12);
        String partner = JSON.readTree(mvc.perform(post("/api/v1/control/partners").with(BookingApiTest.control())
                        .contentType("application/json")
                        .content("{\"name\":\"Audit " + suffix + "\",\"memberSubject\":\"owner-" + suffix + "\"}"))
                .andExpect(status().isCreated()).andReturn().getResponse().getContentAsString()).get("id").asString();
        String specialist = JSON.readTree(mvc.perform(post("/api/v1/control/partners/" + partner + "/specialists")
                        .with(BookingApiTest.control()).contentType("application/json").content("{\"name\":\"Мастер\"}"))
                .andExpect(status().isCreated()).andReturn().getResponse().getContentAsString()).get("id").asString();
        mvc.perform(put("/api/v1/control/partners/" + partner + "/specialists/" + specialist + "/account")
                        .with(BookingApiTest.control()).contentType("application/json")
                        .content("{\"memberSubject\":\"pro-" + suffix + "\"}"))
                .andExpect(status().isOk());

        assertEquals(List.of("partner.created"), actions(partner));
        assertEquals(List.of("specialist.created", "specialist.account_linked"), actions(specialist));
    }

    private List<String> actions(String resource) {
        return db.sql("SELECT action FROM control_configuration_event WHERE resource_id = :r AND actor_subject = 'ctl' ORDER BY id")
                .param("r", resource).query(String.class).list();
    }
}
