package com.zangar.homeservices;

import com.zangar.homeservices.media.InMemoryPhotoStorage;
import com.zangar.homeservices.media.SyntheticImages;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Bean;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** The company logo of an approved partner: OWNER only, two-step upload, the replaced object is removed. */
@SpringBootTest
@AutoConfigureMockMvc
class PartnerLogoApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); r.add("zangar.photos.provider", () -> "fake"); }

    static final InMemoryPhotoStorage STORAGE = new InMemoryPhotoStorage();
    private static final String LOGO = "/api/v1/partner/profile/logo";

    @TestConfiguration
    static class Fakes {
        @Bean InMemoryPhotoStorage fakeStorage() { return STORAGE; }
    }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    private final byte[] photo = SyntheticImages.jpeg(6);

    private String newOwner() throws Exception {
        String owner = "biz-logo-" + BookingApiTest.uid();
        mvc.perform(post("/api/v1/control/partners").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"name\":\"L " + owner + "\",\"memberSubject\":\"" + owner + "\"}")).andExpect(status().isCreated());
        return owner;
    }

    private UUID partnerOf(String subject) {
        return jdbc.sql("SELECT partner_id FROM partner_member WHERE subject = :s").param("s", subject).query(UUID.class).single();
    }

    private ResultActions send(String subject, String path, String revision) throws Exception {
        return mvc.perform(post(path).with(BookingApiTest.as(subject, "business")).contentType("application/json")
                .content("{\"contentType\":\"image/jpeg\",\"sizeBytes\":" + photo.length
                        + (revision == null ? "" : ",\"revision\":\"" + revision + "\"") + "}"));
    }

    private String[] reserve(String owner) throws Exception {
        var body = BookingApiTest.JSON.readTree(send(owner, LOGO, null).andExpect(status().isOk()).andReturn().getResponse().getContentAsString());
        return new String[] {body.get("uploadUrl").asString().substring("https://storage.test/".length()), body.get("revision").asString()};
    }

    private String logoKey(String owner) {
        return jdbc.sql("SELECT logo_key FROM partner WHERE id = :p").param("p", partnerOf(owner)).query(String.class).single();
    }

    private void expectHasLogo(String subject, boolean expected) throws Exception {
        mvc.perform(get("/api/v1/partner/profile").with(BookingApiTest.as(subject, "business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.hasLogo").value(expected));
    }

    @Test void ownerUploadsAndReplacesTheLogo() throws Exception {
        String owner = newOwner();
        expectHasLogo(owner, false);

        String[] first = reserve(owner);
        send(owner, LOGO + "/confirm", first[1]).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("not_uploaded"));
        expectHasLogo(owner, false);
        STORAGE.objects.put(first[0], photo);
        send(owner, LOGO + "/confirm", first[1]).andExpect(status().isNoContent());
        send(owner, LOGO + "/confirm", first[1]).andExpect(status().isNoContent());
        expectHasLogo(owner, true);
        assertThat(logoKey(owner)).isEqualTo(first[0] + ".clean");
        assertThat(STORAGE.objects).containsKey(first[0] + ".clean").doesNotContainKey(first[0]);

        String[] second = reserve(owner);
        STORAGE.objects.put(second[0], photo);
        send(owner, LOGO + "/confirm", second[1]).andExpect(status().isNoContent());
        assertThat(logoKey(owner)).isEqualTo(second[0] + ".clean");
        assertThat(STORAGE.objects).containsKey(second[0] + ".clean").doesNotContainKey(first[0] + ".clean");
    }

    @Test void onlyTheOwnerOfTheCompanyChangesItsLogo() throws Exception {
        String owner = newOwner();
        UUID partner = partnerOf(owner);
        for (String role : new String[] {"MANAGER", "STAFF", "VIEWER"}) {
            String member = "logo-" + role + "-" + BookingApiTest.uid();
            jdbc.sql("INSERT INTO partner_member(subject, partner_id, role) VALUES (:s, :p, :r)")
                    .param("s", member).param("p", partner).param("r", role).update();
            for (String path : new String[] {LOGO, LOGO + "/confirm"}) {
                send(member, path, "0123456789ab").andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("insufficient_role"));
            }
        }
        send("biz-nolink-" + BookingApiTest.uid(), LOGO, null)
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("not_a_partner"));
        // another company's owner cannot confirm this company's upload: the object path carries the partner
        String[] reserved = reserve(owner);
        STORAGE.objects.put(reserved[0], photo);
        send(newOwner(), LOGO + "/confirm", reserved[1]).andExpect(status().isConflict());
        expectHasLogo(owner, false);
    }

    @Test void theOnboardingLogoCountsAndIsReplacedOnTheApplicationToo() throws Exception {
        String owner = newOwner();
        UUID partner = partnerOf(owner);
        String old = "business-logos/" + UUID.randomUUID() + "/" + UUID.randomUUID();
        jdbc.sql("INSERT INTO business_application(id, subject, status, partner_id, logo_key) VALUES (:id, :s, 'ACTIVE', :p, :k)")
                .param("id", UUID.randomUUID()).param("s", owner).param("p", partner).param("k", old).update();
        STORAGE.objects.put(old, photo);
        expectHasLogo(owner, true);

        String[] reserved = reserve(owner);
        STORAGE.objects.put(reserved[0], photo);
        send(owner, LOGO + "/confirm", reserved[1]).andExpect(status().isNoContent());
        assertThat(jdbc.sql("SELECT logo_key FROM business_application WHERE partner_id = :p").param("p", partner)
                .query(String.class).single()).isEqualTo(reserved[0] + ".clean");
        assertThat(STORAGE.objects).doesNotContainKey(old);
    }
}
