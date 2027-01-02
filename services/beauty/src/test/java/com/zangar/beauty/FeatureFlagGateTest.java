package com.zangar.beauty;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;

import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;

/** The partner cabinet flag (beauty.partner_cabinet, ADR-023) gates /api/v1/partner/** fail-closed. */
class FeatureFlagGateTest extends BookingTestBase {

    @BeforeEach
    void flagOn() {
        TestFeatureFlags.ENABLED.set(true);
    }

    @AfterEach
    void resetFlag() {
        TestFeatureFlags.ENABLED.set(true);
        TestFeatureFlags.DISABLED.clear();
        TestFeatureFlags.UNKNOWN.clear();
    }

    @Test
    void enabledFlagLetsPartnerApiThrough() throws Exception {
        Salon salon = salon("Flag Salon");
        ok(get("/api/v1/partner/me").with(as(salon.biz(), "business")));
    }

    @Test
    void unansweredFlagIsReportedAsUnavailableNotSwitchedOff() throws Exception {
        Salon salon = salon("Flag Salon");
        TestFeatureFlags.UNKNOWN.add("beauty.partner_cabinet");

        mvc.perform(get("/api/v1/partner/me").with(as(salon.biz(), "business")))
                .andExpect(status().isServiceUnavailable())
                .andExpect(header().string("Retry-After", "30"))
                .andExpect(jsonPath("$.code").value("direction_unavailable"));
    }

    @Test
    void disabledFlagBlocksPartnerApiButNotControlOrPublic() throws Exception {
        Salon salon = salon("Flag Salon");
        TestFeatureFlags.DISABLED.add("beauty.partner_cabinet");

        mvc.perform(get("/api/v1/partner/me").with(as(salon.biz(), "business")))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.code").value("feature_disabled"));
        mvc.perform(post("/api/v1/partner/specialists").with(as(salon.biz(), "business"))
                        .contentType("application/json").content("{\"name\":\"Blocked\"}"))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.code").value("feature_disabled"));

        // Control and public surfaces are not gated by the cabinet flag.
        MockHttpServletRequestBuilder create = post("/api/v1/control/partners").with(control())
                .contentType("application/json")
                .content("{\"name\":\"Still Works\",\"city\":\"almaty\",\"addressText\":\"Abay 1\",\"memberSubject\":\"flag-ctl-1\"}");
        ok(create);
        mvc.perform(get("/api/v1/public/categories")).andExpect(status().isOk());
    }
}
