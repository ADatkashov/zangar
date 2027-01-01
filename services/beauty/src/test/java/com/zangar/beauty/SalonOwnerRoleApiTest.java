package com.zangar.beauty;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;

import java.util.List;
import org.junit.jupiter.api.Test;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.test.context.bean.override.mockito.MockitoBean;

/** Real token conversion: a salon owner signed in to Business reaches the cabinet without a role from Identity. */
class SalonOwnerRoleApiTest extends BookingTestBase {
    @MockitoBean
    JwtDecoder decoder;

    private int cabinet(String subject, String client) throws Exception {
        String token = subject + "-" + client;
        when(decoder.decode(token)).thenReturn(Jwt.withTokenValue(token).header("alg", "RS256").subject(subject)
                .claim("azp", client).claim("roles", List.of("consumer")).build());
        return mvc.perform(get("/api/v1/partner/services").header("Authorization", "Bearer " + token))
                .andReturn().getResponse().getStatus();
    }

    @Test
    void onlyTheOwnerInTheBusinessAppGetsTheCabinet() throws Exception {
        Salon salon = salon("Owner role");

        assertThat(cabinet(salon.biz(), "zangar-business")).isEqualTo(200);
        assertThat(cabinet(salon.biz(), "zangar-client")).isEqualTo(403);
        assertThat(cabinet("stranger", "zangar-business")).isEqualTo(403);

        jdbc.sql("UPDATE partner SET active = false WHERE id = ?::uuid").param(salon.id()).update();
        assertThat(cabinet(salon.biz(), "zangar-business")).isEqualTo(403);

        Salon other = salon("Removed member");
        jdbc.sql("DELETE FROM partner_member WHERE subject = ?").param(other.biz()).update();
        assertThat(cabinet(other.biz(), "zangar-business")).isEqualTo(403);
    }
}
