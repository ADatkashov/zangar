package com.zangar.homeservices;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.request;

import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.HttpMethod;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.RequestPostProcessor;

/** ADR-016: writes of Control services, districts, zones and promo codes need CATALOG_WRITE; the realm role alone is not enough. */
@SpringBootTest
@AutoConfigureMockMvc
class ControlCatalogRbacTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    private record Write(HttpMethod method, String path, String body) {}

    private static final String ID = UUID.randomUUID().toString();
    private static final String SERVICE = "{\"partnerId\":\"" + ID + "\",\"city\":\"almaty\",\"title\":\"t\",\"summary\":\"s\",\"categoryId\":\"" + ID
            + "\",\"priceFrom\":1,\"priceType\":\"from\",\"durationMinutes\":60,\"warrantyDays\":0,\"active\":true,\"featured\":false,"
            + "\"onlinePayment\":false,\"requiresVisit\":false}";
    private static final String DISTRICT = "{\"city\":\"nowhere\",\"nameRu\":\"a\",\"nameKk\":\"a\",\"nameEn\":\"a\"}";
    private static final String ZONE = "{\"city\":\"nowhere\",\"name\":\"a\",\"polygon\":[{\"lat\":1,\"lon\":1},{\"lat\":1,\"lon\":2},{\"lat\":2,\"lon\":2}]}";
    private static final String PROMO = "\"kind\":\"fixed\",\"value\":1,\"startsAt\":\"2026-01-01T00:00:00Z\",\"endsAt\":\"2027-01-01T00:00:00Z\"}";

    private static final List<Write> WRITES = List.of(
            new Write(HttpMethod.POST, "/api/v1/control/services", SERVICE),
            new Write(HttpMethod.PUT, "/api/v1/control/services/" + ID, SERVICE),
            new Write(HttpMethod.PUT, "/api/v1/control/services/" + ID + "/attributes", "{\"items\":[]}"),
            new Write(HttpMethod.POST, "/api/v1/control/services/" + ID + "/activate", null),
            new Write(HttpMethod.POST, "/api/v1/control/services/" + ID + "/deactivate", null),
            new Write(HttpMethod.POST, "/api/v1/control/services/" + ID + "/moderation", "{\"decision\":\"approve\"}"),
            new Write(HttpMethod.POST, "/api/v1/control/geo/districts", DISTRICT),
            new Write(HttpMethod.PUT, "/api/v1/control/geo/districts/" + ID, DISTRICT),
            new Write(HttpMethod.POST, "/api/v1/control/geo/zones", ZONE),
            new Write(HttpMethod.PUT, "/api/v1/control/geo/zones/" + ID, ZONE),
            new Write(HttpMethod.POST, "/api/v1/control/marketing/promos", "{\"code\":\"RBAC1\"," + PROMO),
            new Write(HttpMethod.PUT, "/api/v1/control/marketing/promos/" + ID, "{" + PROMO),
            new Write(HttpMethod.POST, "/api/v1/control/marketing/promos/" + ID + "/activate", null),
            new Write(HttpMethod.POST, "/api/v1/control/marketing/promos/" + ID + "/deactivate", null));

    private RequestPostProcessor operator(String role) {
        String s = role + "-" + BookingApiTest.uid();
        jdbc.sql("INSERT INTO control_operator (subject, display_name, role, invited_by) VALUES (:s, 'Seed', :r, 'seed')").param("s", s).param("r", role).update();
        return OperatorRbacTest.operator(s);
    }

    private int status(Write w, RequestPostProcessor who) throws Exception {
        var r = request(w.method(), w.path()).with(who);
        if (w.body() != null) r.contentType("application/json").content(w.body());
        return mvc.perform(r).andReturn().getResponse().getStatus();
    }

    @Test void writesAreRefusedWithoutCatalogWrite() throws Exception {
        for (RequestPostProcessor who : List.of(OperatorRbacTest.operator("no-row-" + BookingApiTest.uid()), operator("support"),
                operator("finance"), operator("analyst"), BookingApiTest.as("c", "consumer"))) {
            for (Write w : WRITES) assertThat(status(w, who)).as(w.method() + " " + w.path()).isEqualTo(403);
        }
    }

    @Test void theCatalogOperatorPassesTheGate() throws Exception {
        var catalog = operator("catalog");
        for (Write w : WRITES) assertThat(status(w, catalog)).as(w.method() + " " + w.path()).isNotIn(400, 401, 403, 500);
    }
}
