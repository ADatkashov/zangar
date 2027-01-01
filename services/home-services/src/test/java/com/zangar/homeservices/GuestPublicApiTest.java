package com.zangar.homeservices;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/**
 * Guest mode: the public catalog reads answer anonymously (default/requested city, favourite=false,
 * unread=0) while every personal endpoint stays authenticated. A consumer token still personalizes.
 */
@SpringBootTest
@AutoConfigureMockMvc
class GuestPublicApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    private String isolatedCity() {
        StringBuilder sb = new StringBuilder("g-");
        for (char c : BookingApiTest.uid().replace("-", "").toCharArray()) sb.append((char) ('a' + Character.digit(c, 16)));
        String slug = sb.substring(0, Math.min(20, sb.length()));
        jdbc.sql("INSERT INTO city(slug, name_ru, name_kk, name_en) VALUES (:s, :s, :s, :s)").param("s", slug).update();
        return slug;
    }

    @Test void guestReadsArePublicAndPersonalOnesStayProtected() throws Exception {
        // Seed one partner + active offer in an isolated city through the public APIs.
        String biz = "biz-" + BookingApiTest.uid();
        mvc.perform(post("/api/v1/control/partners").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"name\":\"GuestCo " + biz + "\",\"memberSubject\":\"" + biz + "\"}")).andExpect(status().isCreated());
        String city = isolatedCity();
        String offer = BookingApiTest.JSON.readTree(mvc.perform(post("/api/v1/partner/services").with(BookingApiTest.as(biz, "business"))
                        .contentType("application/json").content("{\"city\":\"" + city + "\",\"title\":\"Guest faucet\",\"summary\":\"s\",\"categoryId\":\"3f1c0001-0000-4000-8000-000000000001\",\"priceFrom\":5000,\"masterName\":\"M\"}"))
                .andExpect(status().isCreated()).andReturn().getResponse().getContentAsString()).get("id").asString();
        String me = "guest-" + BookingApiTest.uid();
        jdbc.sql("INSERT INTO user_profile(subject, city) VALUES (:s, :c)").param("s", me).param("c", city).update();

        // Anonymous home for the requested city: no unread, nobody's favourites.
        mvc.perform(get("/api/v1/me/home?city=" + city)).andExpect(status().isOk())
                .andExpect(jsonPath("$.city.slug").value(city))
                .andExpect(jsonPath("$.unreadNotifications").value(0))
                .andExpect(jsonPath("$.newServices[0].favorite").value(false));
        // Anonymous catalog + details + masters/companies + geo cities.
        mvc.perform(get("/api/v1/me/catalog/services?city=" + city)).andExpect(status().isOk())
                .andExpect(jsonPath("$.items[0].id").value(offer))
                .andExpect(jsonPath("$.items[0].favorite").value(false));
        mvc.perform(get("/api/v1/me/catalog/services/" + offer)).andExpect(status().isOk())
                .andExpect(jsonPath("$.favorite").value(false));
        mvc.perform(get("/api/v1/me/catalog/masters?city=" + city)).andExpect(status().isOk());
        mvc.perform(get("/api/v1/me/catalog/companies?city=" + city)).andExpect(status().isOk())
                .andExpect(jsonPath("$.items[0].name").value("GuestCo " + biz));
        mvc.perform(get("/api/v1/me/geo/cities")).andExpect(status().isOk());
        mvc.perform(get("/api/v1/services?city=" + city)).andExpect(status().isOk());

        // Personal surface stays authenticated for guests.
        mvc.perform(get("/api/v1/me/favorites")).andExpect(status().isUnauthorized());
        mvc.perform(post("/api/v1/booking-requests").contentType("application/json").content("{}")).andExpect(status().isUnauthorized());
        mvc.perform(get("/api/v1/me/orders")).andExpect(status().isUnauthorized());

        // A consumer token still personalizes: profile city without the param, favourite flag after marking.
        mvc.perform(putFavorite(offer, me)).andExpect(status().isNoContent());
        mvc.perform(get("/api/v1/me/home").with(BookingApiTest.as(me, "consumer"))).andExpect(status().isOk())
                .andExpect(jsonPath("$.city.slug").value(city))
                .andExpect(jsonPath("$.newServices[0].favorite").value(true));
        mvc.perform(get("/api/v1/me/catalog/services?city=" + city).with(BookingApiTest.as(me, "consumer"))).andExpect(status().isOk())
                .andExpect(jsonPath("$.items[0].favorite").value(true));
        // ...while the anonymous answer in the same city stays unpersonalized.
        mvc.perform(get("/api/v1/me/catalog/services?city=" + city)).andExpect(status().isOk())
                .andExpect(jsonPath("$.items[0].favorite").value(false));
    }

    private org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder putFavorite(String offer, String me) {
        return org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put("/api/v1/me/favorites/" + offer)
                .with(BookingApiTest.as(me, "consumer"));
    }
}
