package com.zangar.beauty;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.List;
import java.util.concurrent.CompletableFuture;
import org.junit.jupiter.api.Test;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;

/** Invite a specialist and link the account that redeems the code. */
class SpecialistInviteApiTest extends BookingTestBase {
    private MockHttpServletRequestBuilder invite(Salon salon, String specialist) {
        return post("/api/v1/partner/specialists/" + specialist + "/invite").with(as(salon.biz(), "business"));
    }

    private MockHttpServletRequestBuilder accept(String subject, String code) {
        return post("/api/v1/pro/invite/accept").with(as(subject, "pro"))
                .contentType("application/json").content("{\"code\":\"" + code + "\"}");
    }

    private String code(Salon salon, String specialist) throws Exception {
        return ok(invite(salon, specialist)).get("code").asString();
    }

    private void refused(String subject, String code) throws Exception {
        mvc.perform(accept(subject, code)).andExpect(status().isNotFound())
                .andExpect(jsonPath("$.code").value("invite_invalid"));
    }

    @Test
    void invitedSpecialistUsesProWithoutManualSql() throws Exception {
        Salon salon = salon("Link");
        String aida = specialist(salon, "Aida");
        String code = code(salon, aida);

        mvc.perform(get("/api/v1/pro/me").with(as("pro-1", "pro"))).andExpect(status().isForbidden());
        ok(accept("pro-1", code.toLowerCase().replace("-", "")));
        mvc.perform(get("/api/v1/pro/me").with(as("pro-1", "pro"))).andExpect(status().isOk())
                .andExpect(jsonPath("$.id").value(aida));
        ok(accept("pro-1", code)); // retry after a lost response
        refused("pro-2", code);
        mvc.perform(get("/api/v1/partner/specialists").with(as(salon.biz(), "business")))
                .andExpect(jsonPath("$[0].linked").value(true));
        mvc.perform(invite(salon, aida)).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("already_linked"));

        assertThat(jdbc.sql("SELECT action FROM specialist_account_event ORDER BY id").query(String.class).list())
                .containsExactly("invited", "linked");
        assertThat(jdbc.sql("SELECT code_hash FROM specialist_invite").query(String.class).single())
                .hasSize(64).doesNotContain(code.replace("-", ""));
    }

    @Test
    void expiredRevokedAndReplacedCodesAreRefusedAlike() throws Exception {
        Salon salon = salon("Stale");
        String aida = specialist(salon, "Aida");
        String replaced = code(salon, aida);
        String expired = code(salon, aida);
        refused("pro-1", replaced);
        jdbc.sql("UPDATE specialist_invite SET expires_at = current_timestamp - interval '1 minute'").update();
        refused("pro-1", expired);
        String revoked = code(salon, aida);
        mvc.perform(delete("/api/v1/partner/specialists/" + aida + "/invite").with(as(salon.biz(), "business")))
                .andExpect(status().isNoContent());
        refused("pro-1", revoked);
        refused("pro-1", "AAAA-BBBB-CCCC-DDDD");
    }

    @Test
    void anotherSalonCannotInviteRevokeOrUnlink() throws Exception {
        Salon mine = salon("Mine");
        Salon other = salon("Other");
        String theirs = specialist(other, "Aida");
        ok(accept("pro-1", code(other, theirs)));
        for (var request : List.of(invite(mine, theirs),
                delete("/api/v1/partner/specialists/" + theirs + "/invite").with(as(mine.biz(), "business")),
                delete("/api/v1/partner/specialists/" + theirs + "/account").with(as(mine.biz(), "business")))) {
            mvc.perform(request).andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("specialist_not_found"));
        }
        mvc.perform(get("/api/v1/pro/me").with(as("pro-1", "pro"))).andExpect(status().isOk());
    }

    @Test
    void onlySignedInPeopleRedeem() throws Exception {
        mvc.perform(post("/api/v1/pro/invite/accept").with(as("b-1", "business"))
                .contentType("application/json").content("{\"code\":\"x\"}")).andExpect(status().isForbidden());
        mvc.perform(post("/api/v1/pro/invite/accept").contentType("application/json").content("{\"code\":\"x\"}"))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void withoutAnIdentityProviderTheRoleIsHonestlyPending() throws Exception {
        Salon salon = salon("Pending");
        String code = code(salon, specialist(salon, "Aida"));
        mvc.perform(post("/api/v1/pro/invite/accept").with(as("c-1", "consumer"))
                        .contentType("application/json").content("{\"code\":\"" + code + "\"}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.proRole").value("pending"));
        assertThat(jdbc.sql("SELECT attempts FROM pro_role_grant WHERE subject = 'c-1' AND status = 'pending'")
                .query(Integer.class).single()).isZero();
        // Linked is not authorised: Pro stays closed until the token carries the role.
        mvc.perform(get("/api/v1/pro/me").with(as("c-1", "consumer"))).andExpect(status().isForbidden());
    }

    @Test
    void oneAccountOneSalonAndUnlinkFreesBoth() throws Exception {
        Salon first = salon("First");
        Salon second = salon("Second");
        String a = specialist(first, "Aida");
        String b = specialist(second, "Aida");
        ok(accept("pro-1", code(first, a)));
        String code = code(second, b);
        mvc.perform(accept("pro-1", code)).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("already_linked"));
        mvc.perform(delete("/api/v1/partner/specialists/" + a + "/account").with(as(first.biz(), "business")))
                .andExpect(status().isNoContent());
        mvc.perform(get("/api/v1/pro/me").with(as("pro-1", "pro"))).andExpect(status().isForbidden());
        ok(accept("pro-1", code));
    }

    @Test
    void refusalsAreRateLimitedPerAccount() throws Exception {
        Salon salon = salon("Limit");
        String code = code(salon, specialist(salon, "Aida"));
        for (int i = 0; i < 5; i++) refused("guesser", "AAAA-AAAA-AAAA-AAA" + i);
        mvc.perform(accept("guesser", code)).andExpect(status().isTooManyRequests())
                .andExpect(jsonPath("$.code").value("invite_rate_limited"));
        ok(accept("honest", code));
    }

    @Test
    void parallelGuessesCannotPassTheLimit() throws Exception {
        var attempts = java.util.stream.IntStream.range(0, 12)
                .mapToObj(i -> run(accept("burst", "AAAA-AAAA-AAAA-AAAA"))).toList();
        var statuses = attempts.stream().map(CompletableFuture::join).toList();
        assertThat(statuses).filteredOn(s -> s == 404).hasSize(5);
        assertThat(statuses).filteredOn(s -> s == 429).hasSize(7);
    }

    @Test
    void oneCodeLinksExactlyOneOfTwoRacingAccounts() throws Exception {
        for (int round = 0; round < 6; round++) {
            Salon salon = salon("Race " + round);
            String code = code(salon, specialist(salon, "Aida"));
            var statuses = List.of(run(accept("a-" + round, code)), run(accept("b-" + round, code))).stream()
                    .map(CompletableFuture::join).toList();
            assertThat(statuses).containsExactlyInAnyOrder(200, 404);
        }
    }

    private CompletableFuture<Integer> run(MockHttpServletRequestBuilder request) {
        return CompletableFuture.supplyAsync(() -> {
            try {
                return mvc.perform(request).andReturn().getResponse().getStatus();
            } catch (Exception e) {
                throw new IllegalStateException(e);
            }
        });
    }
}
