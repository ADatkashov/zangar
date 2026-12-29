package com.zangar.homeservices;

import com.sun.net.httpserver.HttpServer;
import com.zangar.homeservices.featureflags.infrastructure.HttpDirectionSwitch;
import java.io.IOException;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.concurrent.atomic.AtomicBoolean;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.util.ReflectionTestUtils;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** home_services.enabled off: nothing new is offered, while an order already placed is served to the end. */
@SpringBootTest
@AutoConfigureMockMvc
class DirectionSwitchApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    @Autowired HttpDirectionSwitch direction;

    private final AtomicBoolean open = new AtomicBoolean(true);
    private HttpServer flags;

    // The real switch of the shared context is pointed at a stub: a context of its own would not fit the test heap.
    @BeforeEach
    void connect() throws IOException {
        flags = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        flags.createContext("/", exchange -> {
            byte[] body = ("{\"enabled\":" + open.get() + "}").getBytes(StandardCharsets.UTF_8);
            exchange.sendResponseHeaders(200, body.length);
            exchange.getResponseBody().write(body);
            exchange.close();
        });
        flags.start();
        ReflectionTestUtils.setField(direction, "baseUrl", "http://127.0.0.1:" + flags.getAddress().getPort());
        ReflectionTestUtils.setField(direction, "cacheTtl", Duration.ZERO);
    }

    @AfterEach
    void disconnect() {
        open.set(true);
        direction.isOpen();
        ReflectionTestUtils.setField(direction, "baseUrl", "");
        flags.stop(0);
    }

    private void refused(MockHttpServletRequestBuilder request) throws Exception {
        mvc.perform(request).andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("feature_disabled"));
    }

    private void ok(MockHttpServletRequestBuilder request) throws Exception {
        mvc.perform(request).andExpect(status().isOk());
    }

    @Test void offClosesNewBusinessButNotTheExistingOrder() throws Exception {
        open.set(true);
        JobFlow flow = new JobFlow(mvc);
        JobFlow.Job job = flow.jobAtArrived(3);
        JobFlow.Job toCancel = flow.jobAtArrived(4);
        open.set(false);
        var client = BookingApiTest.as(job.client(), "consumer");
        var business = BookingApiTest.as(job.business(), "business");

        for (String path : java.util.List.of("/api/v1/services", "/api/v1/categories", "/api/v1/me/home",
                "/api/v1/me/catalog/services", "/api/v1/me/catalog/masters", "/api/v1/me/catalog/companies")) {
            refused(get(path));
        }
        refused(post("/api/v1/booking-requests").with(client).contentType("application/json").content("{}"));
        refused(post("/api/v1/booking-requests/" + job.id() + "/reschedule").with(client)
                .contentType("application/json").content("{}"));
        refused(post("/api/v1/partner/services").with(business).contentType("application/json").content("{}"));
        refused(put("/api/v1/business-onboarding/company").with(business).contentType("application/json").content("{}"));
        refused(post("/api/v1/pro/invite/accept").with(BookingApiTest.as("new-pro", "pro"))
                .contentType("application/json").content("{}"));
        // The switch never replaces authentication: a guest still gets 401 on a personal endpoint.
        mvc.perform(post("/api/v1/booking-requests")).andExpect(status().isUnauthorized());

        ok(get("/api/v1/booking-requests/" + job.id()).with(client));
        ok(get("/api/v1/me/orders").with(client));
        ok(get("/api/v1/me/orders/" + job.id()).with(client));
        ok(get("/api/v1/partner/booking-requests").with(business));
        ok(get("/api/v1/pro/jobs").with(BookingApiTest.as(job.pro(), "pro")));
        flow.finish(job);
        ok(post("/api/v1/partner/booking-requests/" + toCancel.id() + "/cancel")
                .with(BookingApiTest.as(toCancel.business(), "business")));
        ok(get("/api/v1/control/orders").with(BookingApiTest.control()));
        ok(get("/api/v1/control/partners").with(BookingApiTest.control()));
    }
}
