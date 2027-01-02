package com.zangar.beauty;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;

import com.zangar.beauty.shared.GlobalEvents;
import com.zangar.beauty.shared.PushRestrictions;
import com.zangar.beauty.shared.SalonCities;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.ApplicationContext;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;

/** The default: the global data channel is off, nothing of it runs and nothing is queued. */
@SpringBootTest
@AutoConfigureMockMvc
class GlobalChannelOffApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;
    @Autowired ApplicationContext context;

    @Test
    void nothingIsReportedOrValidatedWhileTheChannelIsOff() throws Exception {
        assertThat(context.getBeanNamesForType(GlobalEvents.class)).isEmpty();
        assertThat(context.getBeanNamesForType(SalonCities.class)).isEmpty();
        assertThat(context.getBeanNamesForType(PushRestrictions.class)).isEmpty();
        long before = queued();
        var control = jwt().jwt(j -> j.subject("ctl-1").audience(List.of("zangar-api", "zangar-control-api")))
                .authorities(new SimpleGrantedAuthority("ROLE_control"));
        var created = mvc.perform(post("/api/v1/control/partners").with(control).contentType("application/json")
                .content("{\"name\":\"Off\",\"city\":\"any-town\",\"memberSubject\":\"off-" + UUID.randomUUID()
                        + "\"}")).andReturn().getResponse();
        assertThat(created.getStatus()).isEqualTo(201);
        var consumer = jwt().jwt(j -> j.subject("off-consumer").claim("azp", "zangar-client"))
                .authorities(new SimpleGrantedAuthority("ROLE_consumer"));
        assertThat(mvc.perform(put("/api/v1/notifications/preferences?app=client").with(consumer)
                .contentType("application/json").content("{\"pushEnabled\":false}")).andReturn().getResponse()
                .getStatus()).isEqualTo(200);
        assertThat(queued()).isEqualTo(before).isZero();
    }

    private long queued() {
        return jdbc.sql("SELECT count(*) FROM global_outbox").query(Long.class).single();
    }
}
