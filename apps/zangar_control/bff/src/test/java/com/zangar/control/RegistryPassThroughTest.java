package com.zangar.control;

import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.when;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

import java.time.Instant;
import java.util.List;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.security.oauth2.jwt.*;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

/** The default deployment: no registry service is configured, so its routes answer honestly and go nowhere. */
@SpringBootTest(properties = {"control.issuer=https://identity.test/realms/dev", "control.origin=https://control.test",
        "control.backend=https://home.test", "control.secret=test-only"})
@AutoConfigureMockMvc
class RegistryPassThroughTest {
    private static final List<String> ROUTES = List.of("/api/v1/control/shard-registry",
            "/api/v1/control/shard-registry/changes", "/api/v1/control/shard-registry/migrations");

    @Autowired MockMvc mvc;
    @MockitoBean JwtDecoder decoder;

    @Test void isOffByDefaultAndStillRequiresAnOperator() throws Exception {
        for (String path : ROUTES) {
            mvc.perform(get(path)).andExpect(status().isUnauthorized());
        }
        when(decoder.decode(anyString())).thenReturn(operator("consumer"), operator("control"));
        mvc.perform(get(ROUTES.get(0)).with(oidcLogin()).with(oauth2Client("control").principalName("operator")))
                .andExpect(status().isForbidden());
        mvc.perform(get(ROUTES.get(0)).with(oidcLogin()).with(oauth2Client("control").principalName("operator")))
                .andExpect(status().isServiceUnavailable())
                .andExpect(jsonPath("$.code").value("registry_not_configured"));
    }

    private Jwt operator(String role) {
        return Jwt.withTokenValue("test-access").header("alg", "RS256").subject("operator").claim("typ", "Bearer")
                .claim("roles", List.of(role)).claim("azp", "zangar-control-web")
                .audience(List.of("zangar-api", "zangar-control-api")).expiresAt(Instant.now().plusSeconds(300)).build();
    }
}
