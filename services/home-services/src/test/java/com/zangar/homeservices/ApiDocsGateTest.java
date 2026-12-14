package com.zangar.homeservices;

import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.web.servlet.MockMvc;

/** PROD shape (audit P2-7): with `zangar.security.api-docs-public=false` the OpenAPI schema is
 *  authenticated-only; anonymous callers get the unified 401. The public default is covered by
 *  ApiSecurityTest (DEV deploy verification reads it anonymously). */
@SpringBootTest
@AutoConfigureMockMvc
@TestPropertySource(properties = "zangar.security.api-docs-public=false")
class ApiDocsGateTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;

    @Test void apiDocsRequireAuthenticationWhenNotPublic() throws Exception {
        mvc.perform(get("/v3/api-docs"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.code").value("unauthorized"));
        mvc.perform(get("/v3/api-docs").with(jwt().jwt(j -> j.subject("docs-reader"))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.openapi").exists());
    }
}
