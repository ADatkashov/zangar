package com.zangar.homeservices;

import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.mock.web.MockHttpServletResponse;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.head;

/** The public landing page and the app association files of the deep link host. */
@SpringBootTest(properties = {
        "zangar.marketing-links.android-store-url=https://play.example.invalid/app?id=a&hl=ru",
        "zangar.marketing-links.ios-store-url=javascript:alert(1)",
        "zangar.marketing-links.android-package=kz.zangar.zangar_client",
        "zangar.marketing-links.android-sha256=ab:ab:ab:ab:ab:ab:ab:ab:ab:ab:ab:ab:ab:ab:ab:ab:ab:ab:ab:ab:ab:ab:ab:ab:ab:ab:ab:ab:ab:ab:ab:ab",
        "zangar.marketing-links.ios-app-id=not-an-app-id"})
@AutoConfigureMockMvc
class MarketingDeepLinkPageTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    private MockHttpServletResponse call(MockHttpServletRequestBuilder request) throws Exception {
        return mvc.perform(request).andReturn().getResponse();
    }

    private void flag(boolean on) {
        jdbc.sql("UPDATE mkt_feature_flag SET enabled = :on WHERE flag_key = 'marketing.deep_links'").param("on", on).update();
    }

    private String link(String target) {
        String code = "p-" + UUID.randomUUID().toString().substring(0, 8);
        jdbc.sql("INSERT INTO mkt_deep_link (code, target, vertical, utm_source, utm_medium, created_by) "
                + "VALUES (:c, :t, 'home_services', 'flyer', 'qr', 'test')").param("c", code).param("t", target).update();
        return code;
    }

    @Test void thePageOpensTheAppInTheVisitorsLanguageAndIsHonestWhenOff() throws Exception {
        String code = link("home");
        String partner = link("partner_signup");
        try {
            flag(false);
            var off = call(get("/l/" + code).header("Accept-Language", "en-US,en;q=0.9"));
            assertThat(off.getStatus()).isEqualTo(404);
            assertThat(off.getContentAsString()).contains("This link is not available").doesNotContain("zangar://");

            flag(true);
            var page = call(get("/l/" + code + "?utm_source=%3Cscript%3E"));
            assertThat(page.getStatus()).isEqualTo(200);
            assertThat(page.getContentType()).startsWith("text/html");
            assertThat(page.getHeader("Content-Security-Policy")).startsWith("default-src 'none'; style-src 'sha256-");
            assertThat(page.getHeader("Referrer-Policy")).isEqualTo("no-referrer");
            assertThat(page.getContentAsString())
                    .contains("lang=\"ru\"", "href=\"zangar://l/" + code + "\"", "https://play.example.invalid/app?id=a&amp;hl=ru")
                    .doesNotContain("<script", "javascript:", "http-equiv");
            assertThat(call(get("/l/" + code + "?lang=kk")).getContentAsString()).contains("lang=\"kk\"");
            assertThat(call(get("/l/" + partner)).getContentAsString()).contains("zangar-business://l/" + partner);
            assertThat(call(head("/l/" + code)).getStatus()).isEqualTo(200);
            assertThat(call(get("/l/%3Cb%3E")).getContentAsString()).doesNotContain("<b>");
            assertThat(jdbc.sql("SELECT count(*) FROM mkt_deep_link_daily WHERE code = :c").param("c", code)
                    .query(Long.class).single()).isZero();
        } finally {
            flag(false);
        }
    }

    @Test void anAssociationFileExistsOnlyForWellFormedSettings() throws Exception {
        var android = call(get("/.well-known/assetlinks.json"));
        assertThat(android.getStatus()).isEqualTo(200);
        assertThat(android.getContentType()).startsWith("application/json");
        assertThat(android.getContentAsString()).contains("kz.zangar.zangar_client", "AB:AB");
        assertThat(call(get("/.well-known/apple-app-site-association")).getStatus()).isEqualTo(404);
    }
}
