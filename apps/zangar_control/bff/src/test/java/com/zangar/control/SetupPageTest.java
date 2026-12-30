package com.zangar.control;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;

@SpringBootTest
@ActiveProfiles("setup")
@AutoConfigureMockMvc
class SetupPageTest {
    @Autowired MockMvc mvc;

    @Test void setupPagesCarryTheSamePolicy() throws Exception {
        mvc.perform(get("/oauth2/authorization/control"))
                .andExpect(header().string("Content-Security-Policy",
                        org.hamcrest.Matchers.containsString("frame-ancestors 'none'")))
                .andExpect(header().string("Referrer-Policy", "no-referrer"));
    }

    @Test void noLoginOrAdminAccessBeforeProvisioning() throws Exception {
        mvc.perform(get("/control/session")).andExpect(status().isUnauthorized());
        mvc.perform(get("/api/v1/control/dashboard")).andExpect(status().isUnauthorized());
        mvc.perform(get("/beauty/api/v1/control/me")).andExpect(status().isUnauthorized());
        mvc.perform(get("/flags/api/v1/control/feature-flags")).andExpect(status().isUnauthorized());
        mvc.perform(get("/oauth2/authorization/control")).andExpect(status().isServiceUnavailable());
        mvc.perform(get("/login/oauth2/code/control")).andExpect(status().isUnauthorized());
    }
}
