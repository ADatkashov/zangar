package com.zangar.homeservices;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;

/** A new service takes a city the directory knows and keeps active; its orders inherit that city. */
@SpringBootTest
@AutoConfigureMockMvc
class PartnerServiceCityApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void database(DynamicPropertyRegistry r) {
        props(r);
    }

    @MockitoBean JwtDecoder decoder;
    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    private static final String OFFER = "\"title\":\"Кран\",\"summary\":\"s\",\"categoryId\":\"3f1c0001-0000-4000-8000-000000000001\",\"priceFrom\":5000,\"masterName\":\"M\"";

    private String partner() throws Exception {
        String biz = "biz-" + BookingApiTest.uid();
        mvc.perform(post("/api/v1/control/partners").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"name\":\"C " + biz + "\",\"memberSubject\":\"" + biz + "\"}")).andExpect(status().isCreated());
        return biz;
    }

    private ResultActions create(String biz, String city) throws Exception {
        return mvc.perform(post("/api/v1/partner/services").with(BookingApiTest.as(biz, "business")).contentType("application/json")
                .content("{\"city\":\"" + city + "\"," + OFFER + "}"));
    }

    private long offers(String city) {
        return jdbc.sql("SELECT count(*) FROM service_offer WHERE city = :c").param("c", city).query(Long.class).single();
    }

    @Test
    void anUnknownCityIsRejectedAndNothingIsStored() throws Exception {
        String biz = partner();
        create(biz, "no-such-city").andExpect(status().isUnprocessableEntity()).andExpect(jsonPath("$.code").value("invalid_city"));
        assertThat(offers("no-such-city")).isZero();
        // The previous Business release sends the company's city or almaty: both are directory cities.
        for (String city : new String[] {"almaty", "astana"}) {
            create(biz, city).andExpect(status().isCreated()).andExpect(jsonPath("$.city").value(city));
        }
    }

    @Test
    void aSwitchedOffCityTakesNoNewServiceButKeepsTheExistingOnesEditable() throws Exception {
        String biz = partner();
        String city = "off-" + UUID.randomUUID().toString().chars().filter(Character::isLetterOrDigit).limit(12)
                .mapToObj(c -> String.valueOf((char) ('a' + c % 26))).collect(java.util.stream.Collectors.joining());
        ensureCity(city);
        create(biz, city).andExpect(status().isCreated());
        String id = jdbc.sql("SELECT id::text FROM service_offer WHERE city = :c").param("c", city).query(String.class).single();
        jdbc.sql("UPDATE city SET active = false WHERE slug = :c").param("c", city).update();

        create(biz, city).andExpect(status().isUnprocessableEntity()).andExpect(jsonPath("$.code").value("invalid_city"));
        assertThat(offers(city)).isEqualTo(1);
        mvc.perform(put("/api/v1/partner/services/" + id).with(BookingApiTest.as(biz, "business")).contentType("application/json")
                        .content("{" + OFFER.replace("5000", "6000") + "}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.city").value(city)).andExpect(jsonPath("$.priceFrom").value(6000));
    }

    @Test
    void aNewServiceNeedsACategoryAndAnEditNeverRemovesIt() throws Exception {
        String biz = partner();
        String bare = "\"title\":\"Кран\",\"summary\":\"s\",\"priceFrom\":5000,\"masterName\":\"M\"";
        long before = offers("almaty");
        mvc.perform(post("/api/v1/partner/services").with(BookingApiTest.as(biz, "business")).contentType("application/json")
                        .content("{\"city\":\"almaty\"," + bare + "}"))
                .andExpect(status().isUnprocessableEntity()).andExpect(jsonPath("$.code").value("category_required"));
        assertThat(offers("almaty")).isEqualTo(before);

        String body = create(biz, "almaty").andExpect(status().isCreated()).andReturn().getResponse().getContentAsString();
        String id = com.jayway.jsonpath.JsonPath.read(body, "$.id");
        mvc.perform(put("/api/v1/partner/services/" + id).with(BookingApiTest.as(biz, "business")).contentType("application/json")
                        .content("{" + bare + "}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.categoryId").value("3f1c0001-0000-4000-8000-000000000001"));
    }
}
