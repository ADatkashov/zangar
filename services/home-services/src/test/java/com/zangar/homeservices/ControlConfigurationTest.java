package com.zangar.homeservices;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@org.springframework.transaction.annotation.Transactional
@SpringBootTest
@AutoConfigureMockMvc
class ControlConfigurationTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;

    @Test void addsAHiddenCityOnce(@Autowired org.springframework.jdbc.core.simple.JdbcClient jdbc) throws Exception {
        String path = "/api/v1/control/cities";
        String body = """
                {"slug":"testopolis","nameRu":"Тест","nameKk":"Тест","nameEn":"Testopolis"}
                """;
        mvc.perform(post(path).contentType("application/json").content(body).with(BookingApiTest.as("partner", "business")))
                .andExpect(status().isForbidden());
        mvc.perform(post(path).contentType("application/json").content(body.replace("testopolis", "No Slug")).with(BookingApiTest.control()))
                .andExpect(status().isBadRequest());
        mvc.perform(post(path).contentType("application/json").content(body).with(BookingApiTest.control()))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.slug").value("testopolis")).andExpect(jsonPath("$.active").value(false));
        mvc.perform(post(path).contentType("application/json").content(body).with(BookingApiTest.control()))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("city_exists"));
        org.assertj.core.api.Assertions.assertThat(jdbc.sql("""
                SELECT action FROM control_configuration_event
                WHERE actor_subject = 'ctl' AND xmin = pg_current_xact_id()::xid
                """).query(String.class).list()).containsExactly("city.create");
    }

    @Test void checkBoundsAndRecordOnlySuccessfulChanges(@Autowired org.springframework.jdbc.core.simple.JdbcClient jdbc) throws Exception {
        String city = "/api/v1/control/cities/almaty";
        String names = """
                {"nameRu":"Алматы","nameKk":"Алматы","nameEn":"Almaty",
                """;
        String valid = names + "\"centerLat\":43.2,\"centerLon\":76.9}";
        mvc.perform(put(city).contentType("application/json").content(valid)).andExpect(status().isUnauthorized());
        mvc.perform(put(city).contentType("application/json").content(valid).with(BookingApiTest.as("partner", "business")))
                .andExpect(status().isForbidden());
        for (String invalid : new String[]{"\"centerLat\":91,\"centerLon\":76", "\"centerLat\":1,\"centerLon\":-181",
                "\"south\":-91,\"north\":45,\"west\":0,\"east\":30", "\"centerLat\":42", "\"north\":40"}) {
            mvc.perform(put(city).contentType("application/json").content(names + invalid + "}").with(BookingApiTest.control()))
                    .andExpect(status().is(422)).andExpect(jsonPath("$.code").value("invalid_geo_box"));
        }
        mvc.perform(put(city).contentType("application/json").content(valid).with(BookingApiTest.control()))
                .andExpect(status().isOk()).andExpect(jsonPath("$.centerLat").value(43.2));
        String banner = """
                {"titleRu":"А","titleEn":"A","titleKk":"А","ctaRu":"А","ctaKk":"А","ctaEn":"A","actionType":"catalog"}
                """;
        mvc.perform(post("/api/v1/control/banners").contentType("application/json").content(banner).with(BookingApiTest.control()))
                .andExpect(status().isCreated());
        org.assertj.core.api.Assertions.assertThat(jdbc.sql("""
                SELECT action FROM control_configuration_event
                WHERE actor_subject = 'ctl' AND xmin = pg_current_xact_id()::xid ORDER BY id
                """).query(String.class).list()).containsExactly("city.update", "banner.create");
    }
}
