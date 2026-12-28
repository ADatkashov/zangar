package com.zangar.homeservices;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;
import org.springframework.test.web.servlet.request.RequestPostProcessor;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** Server-driven verticals: what a guest sees per city and language, and Control's audited, permission-checked settings. */
@SpringBootTest
@AutoConfigureMockMvc
class VerticalApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) {
        props(r);
        r.add("zangar.control.bootstrap-super-admins", () -> "ctl");
    }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    private static final String BEAUTY = """
            {"enabled":%s,"sortOrder":%d,"cities":[%s],"titleRu":"Красота","titleKk":"Сұлулық","titleEn":"Beauty",
             "subtitleRu":"Салоны и специалисты красоты","subtitleKk":"Салондар мен сұлулық мамандары",
             "subtitleEn":"Salons and beauty specialists","icon":"spa"}""";

    private ResultActions save(RequestPostProcessor who, String code, String body) throws Exception {
        return mvc.perform(put("/api/v1/control/verticals/" + code).with(who).contentType("application/json").content(body));
    }

    private ResultActions offered(String city, String lang) throws Exception {
        return mvc.perform(get("/api/v1/verticals").param("city", city).param("lang", lang));
    }

    @Test void aGuestSeesOnlyWhatTheCityHasInTheConfiguredOrderAndLanguage() throws Exception {
        jdbc.sql("INSERT INTO city(slug, name_ru, name_kk, name_en) VALUES ('vertical-city', 'В', 'В', 'V') ON CONFLICT DO NOTHING").update();
        // seeded: home services on, beauty off
        offered("almaty", "ru").andExpect(status().isOk()).andExpect(jsonPath("$.items.length()").value(1))
                .andExpect(jsonPath("$.items[0].code").value("home_services")).andExpect(jsonPath("$.items[0].title").value("Услуги для дома"))
                .andExpect(jsonPath("$.items[0].icon").value("home_repair"));
        offered("almaty", "kk").andExpect(jsonPath("$.items[0].title").value("Үй қызметтері"));
        offered("almaty", "en").andExpect(jsonPath("$.items[0].title").value("Home services"));
        offered("nowhere", "ru").andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("city_not_found"));
        mvc.perform(get("/api/v1/verticals")).andExpect(status().isBadRequest());

        try {
            save(BookingApiTest.control(), "beauty", BEAUTY.formatted(true, 5, "\"vertical-city\",\"vertical-city\""))
                    .andExpect(status().isOk()).andExpect(jsonPath("$.cities.length()").value(1)).andExpect(jsonPath("$.enabled").value(true));
            offered("vertical-city", "en").andExpect(jsonPath("$.items.length()").value(2))
                    .andExpect(jsonPath("$.items[0].code").value("beauty")).andExpect(jsonPath("$.items[1].code").value("home_services"))
                    .andExpect(jsonPath("$.items[0].subtitle").value("Salons and beauty specialists"));
            offered("almaty", "ru").andExpect(jsonPath("$.items.length()").value(1));
            mvc.perform(get("/api/v1/control/verticals").with(BookingApiTest.control())).andExpect(status().isOk())
                    .andExpect(jsonPath("$.items[0].code").value("beauty")).andExpect(jsonPath("$.items[0].cities[0]").value("vertical-city"));
            assertThat(jdbc.sql("SELECT count(*) FROM control_configuration_event WHERE action = 'vertical.update' AND resource_id = 'beauty'")
                    .query(Integer.class).single()).isEqualTo(1);
        } finally {
            save(BookingApiTest.control(), "beauty", BEAUTY.formatted(false, 20, "")).andExpect(status().isOk());
        }
    }

    @Test void changesNeedTheCatalogPermissionAndValidInput() throws Exception {
        String body = BEAUTY.formatted(false, 20, "");
        mvc.perform(get("/api/v1/control/verticals")).andExpect(status().isUnauthorized());
        mvc.perform(get("/api/v1/control/verticals").with(BookingApiTest.as("c", "consumer"))).andExpect(status().isForbidden());
        save(OperatorRbacTest.operator("no-rights"), "beauty", body).andExpect(status().isForbidden());
        save(BookingApiTest.control(), "taxi", body).andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("vertical_not_found"));
        save(BookingApiTest.control(), "beauty", BEAUTY.formatted(false, 20, "\"nowhere\"")).andExpect(status().isNotFound());
        save(BookingApiTest.control(), "beauty", body.replace("\"Beauty\"", "\" \"")).andExpect(status().isBadRequest());
        save(BookingApiTest.control(), "beauty", body.replace("\"spa\"", "\"../x\"")).andExpect(status().isBadRequest());
    }
}
