package com.zangar.homeservices;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;

/** Default configuration (no provider approved): photo upload is refused honestly and nothing is stored. */
@SpringBootTest
@AutoConfigureMockMvc
class PhotoStorageNotConfiguredTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;

    @Test void uploadIsRefusedWith503AndNoRowIsCreated() throws Exception {
        JobFlow.Job j = new JobFlow(mvc).jobAtArrived(25);
        mvc.perform(post("/api/v1/pro/jobs/" + j.id() + "/photos").with(BookingApiTest.as(j.pro(), "pro")).contentType("application/json")
                .content("{\"kind\":\"before\",\"contentType\":\"image/jpeg\",\"sizeBytes\":1000}"))
                .andExpect(status().isServiceUnavailable()).andExpect(jsonPath("$.code").value("storage_not_configured"));
        mvc.perform(get("/api/v1/pro/jobs/" + j.id() + "/photos").with(BookingApiTest.as(j.pro(), "pro")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.length()").value(0));
        assertThat(j.id()).isNotNull();
    }
}
