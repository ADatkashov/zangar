package com.zangar.control;

import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.when;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.time.Instant;
import java.util.List;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

/** Without the optional upstreams the console starts as before and their paths do not exist. */
@SpringBootTest(properties = {"control.issuer=https://identity.test/realms/dev", "control.origin=https://control.test",
        "control.backend=https://home.test", "control.beauty-backend=", "control.flags-backend=", "control.secret=test-only"})
@AutoConfigureMockMvc
class BeautyAbsentTest {
    @Autowired MockMvc mvc;
    @MockitoBean JwtDecoder decoder;

    @Test void beautyPathsAnswerNotFound() throws Exception {
        when(decoder.decode(anyString())).thenReturn(Jwt.withTokenValue("access").header("alg", "RS256")
                .subject("operator").claim("typ", "Bearer").claim("roles", List.of("control"))
                .claim("azp", "zangar-control-web").audience(List.of("zangar-api", "zangar-control-api"))
                .expiresAt(Instant.now().plusSeconds(300)).build());
        mvc.perform(get("/beauty/api/v1/control/me").with(oidcLogin())
                .with(oauth2Client("control").principalName("operator"))).andExpect(status().isNotFound());
        mvc.perform(get("/flags/api/v1/control/feature-flags").with(oidcLogin())
                .with(oauth2Client("control").principalName("operator"))).andExpect(status().isNotFound());
    }
}
