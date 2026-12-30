package com.zangar.platformcore;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.zangar.globaldata.Delivery;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.Random;
import java.util.function.Supplier;
import org.junit.jupiter.api.Test;
import org.springframework.jdbc.core.JdbcTemplate;

/** Conflicts between the domains are resolved the same way in any order of arrival. */
class IdentityMergeTest extends IdentityFixture {
    private boolean marketingPush(String audience) {
        return account(ALICE).path("marketing").path(audience).path("push").asBoolean(false);
    }

    private boolean notification(String app, String setting) {
        return account(ALICE).path("notifications").path(app).path(setting).asBoolean(true);
    }

    @Test
    void oneIdentityHoldsTheNewestProfileAndTheRolesOfEveryDomain() {
        state("home", "profile", ALICE, profile(ALICE, "Home name", T2));
        state("beauty", "profile", ALICE, profile(ALICE, "Older name", T1));
        for (String domain : List.of("home", "beauty")) {
            state(domain, "operator", ALICE, person(ALICE, T1).put("displayName", "Op")
                    .put("role", domain.equals("home") ? "super_admin" : "support").put("active", true));
        }
        assertThat(account(ALICE).path("profile").path("displayName").asString()).isEqualTo("Home name");
        // Each domain sees its own role only.
        assertThat(account(ALICE).path("operatorRoles").path("home").path("role").asString()).isEqualTo("super_admin");
        assertThat(publishedTo("beauty", "account", ALICE).path("operatorRoles").path("beauty").path("role").asString())
                .isEqualTo("support");
        assertThat(account(ALICE).path("operatorRoles").has("beauty")).isFalse();

        gone("home", "profile", ALICE);
        assertThat(account(ALICE).path("profile").path("displayName").asString()).isEqualTo("Older name");
    }

    @Test
    void aWithdrawalWinsOverAnOlderAnEqualAndATimelessPermission() {
        consents("home", consent(ALICE, "CLIENT", false, T2));
        consents("beauty", consent(ALICE, "CLIENT", true, T1));
        assertThat(marketingPush("CLIENT")).isFalse();
        consents("beauty", consent(ALICE, "CLIENT", true, T2));
        assertThat(marketingPush("CLIENT")).isFalse();
        consents("beauty", consent(ALICE, "CLIENT", true, null));
        assertThat(marketingPush("CLIENT")).isFalse();

        consents("home", consent(ALICE, "CLIENT", true, T3));
        assertThat(marketingPush("CLIENT")).as("a later explicit opt-in").isTrue();
        // A withdrawal that cannot say when counts from when it was reported.
        consents("beauty", consent(ALICE, "CLIENT", false, null));
        assertThat(marketingPush("CLIENT")).isFalse();
    }

    @Test
    void consentStartsOffAndATimelessPermissionNeverGrantsIt() {
        consents("home", consent(ALICE, "CLIENT", true, null));
        assertThat(marketingPush("CLIENT")).isFalse();
    }

    @Test
    void audiencesAreIndependent() {
        consents("home", consent(ALICE, "CLIENT", true, T1));
        consents("home", consent(ALICE, "PRO", true, T1));
        consents("home", consent(ALICE, "PRO", false, T2));
        assertThat(marketingPush("CLIENT")).isTrue();
        assertThat(marketingPush("PRO")).isFalse();
        assertThat(account(ALICE).path("marketing").has("BUSINESS")).isFalse();
    }

    @Test
    void switchingPushOffAlsoStopsMarketingPushAndOnlyAnExplicitActSwitchesItBackOn() {
        consents("home", consent(ALICE, "CLIENT", true, T1));
        consents("home", consent(ALICE, "BUSINESS", true, T1));
        prefers("beauty", preference(ALICE, "client", "push", false, T2));
        assertThat(marketingPush("CLIENT")).isFalse();
        assertThat(marketingPush("BUSINESS")).as("another app").isTrue();
        // A snapshot row of the other domain says "on" without an act: ambiguous, so it changes nothing.
        prefers("home", preference(ALICE, "client", "push", true, null));
        prefers("home", preference(ALICE, "client", "push", true, T1));
        assertThat(notification("client", "push")).isFalse();
        prefers("home", preference(ALICE, "client", "push", true, T3));
        assertThat(notification("client", "push")).isTrue();
        assertThat(marketingPush("CLIENT")).as("the consent was never withdrawn").isTrue();
    }

    @Test
    void everyOrderOfArrivalGivesTheSameResult() {
        List<Supplier<Delivery.Status>> acts = new ArrayList<>(List.of(
                () -> consents("home", consent(ALICE, "CLIENT", true, T1)),
                () -> consents("beauty", consent(ALICE, "CLIENT", false, T2)),
                () -> consents("home", consent(ALICE, "CLIENT", true, T3)),
                () -> prefers("home", preference(ALICE, "client", "orders", false, T2)),
                () -> prefers("beauty", preference(ALICE, "client", "orders", true, T1)),
                () -> state("home", "profile", ALICE, profile(ALICE, "Newer", T2)),
                () -> state("beauty", "profile", ALICE, profile(ALICE, "Older", T1)),
                () -> state("home", "delivery_pref", ALICE + ":CLIENT", delivery(5, T1)),
                () -> state("beauty", "delivery_pref", ALICE + ":CLIENT", delivery(1, T1))));
        Object first = null;
        Random random = new Random(7);
        for (int run = 0; run < 6; run++) {
            wipe();
            Collections.shuffle(acts, random);
            acts.forEach(Supplier::get);
            Object result = account(ALICE);
            assertThat(first == null || result.equals(first)).as("run %d", run).isTrue();
            first = result;
        }
        assertThat(marketingPush("CLIENT")).isTrue();
        assertThat(notification("client", "orders")).isFalse();
        assertThat(account(ALICE).path("marketing").path("CLIENT").path("delivery").path("maxPerWeek").asInt())
                .as("between equally new preferences the quieter one").isEqualTo(1);
    }

    private static tools.jackson.databind.JsonNode delivery(int cap, Instant at) {
        return person(ALICE, at).put("audience", "CLIENT").put("quietStartMinute", 1260).put("quietEndMinute", 540)
                .put("maxPerWeek", cap);
    }

    @Test
    void theDeviceSeenLastWinsTheTokenAndLosingItLosesNoPreference() {
        consents("home", consent(ALICE, "CLIENT", true, T1));
        prefers("home", preference(ALICE, "client", "reminders", false, T1));
        state("home", "device", "client:" + PHONE_1, device(ALICE, PHONE_1, TOKEN, T1));
        state("beauty", "device", "client:" + PHONE_2, device(BORIS, PHONE_2, TOKEN, T2));
        assertThat(published("device", "client:" + PHONE_1)).isNull();
        assertThat(published("device", "client:" + PHONE_2).path("subject").asString()).isEqualTo(BORIS);
        assertThat(marketingPush("CLIENT")).isTrue();
        assertThat(notification("client", "reminders")).isFalse();

        // An older registration arriving late takes nothing back.
        state("home", "device", "client:" + PHONE_1, device(ALICE, PHONE_1, TOKEN, T1));
        assertThat(published("device", "client:" + PHONE_1)).isNull();
    }

    @Test
    void aRemovedDeviceDoesNotReturnFromTheOtherDomainsOlderRow() {
        state("home", "device", "client:" + PHONE_1, device(ALICE, PHONE_1, TOKEN, T1));
        state("beauty", "device", "client:" + PHONE_1, device(ALICE, PHONE_1, TOKEN, T2));
        gone("beauty", "device", "client:" + PHONE_1);
        assertThat(published("device", "client:" + PHONE_1)).isNull();
    }

    @Test
    void aResynchronisationChangesNothing() {
        List<Runnable> current = List.of(
                () -> state("home", "profile", ALICE, profile(ALICE, "Name", T1)),
                () -> state("home", "address", PHONE_1, address(ALICE, "Synthetic street 1", T1)),
                () -> state("home", "device", "client:" + PHONE_1, device(ALICE, PHONE_1, TOKEN, T1)),
                () -> consents("home", consent(ALICE, "CLIENT", true, T1)),
                () -> consents("home", consent(ALICE, "PRO", false, null)));
        current.forEach(Runnable::run);
        long head = head();
        current.forEach(Runnable::run);
        current.forEach(Runnable::run);
        assertThat(head()).isEqualTo(head);
        assertThat(count("core.identity_choice")).isEqualTo(2);
        assertThat(count("core.identity_record")).isEqualTo(3);
    }

    @Test
    void aBrokenPayloadIsRefusedForGoodAndStoresNothing() {
        List<Delivery.Result> refused = List.of(
                send("home", "identity.profile.state", "profile", BORIS, profile(ALICE, "x", T1)),
                send("home", "identity.profile.state", "profile", ALICE,
                        profile(ALICE, "x", Instant.now().plusSeconds(3600))),
                send("home", "identity.device.state", "device", "pro:" + PHONE_1,
                        device(ALICE, PHONE_1, TOKEN, T1)),
                send("home", "identity.consent.recorded", "consent", ALICE,
                        consent(ALICE, "EVERYONE", true, T1)),
                send("home", "identity.address.state", "address", PHONE_1,
                        address(ALICE, "Synthetic street 1", T1).put("latitude", 43.2)));
        assertThat(refused).allSatisfy(result -> {
            assertThat(result.code()).isEqualTo("invalid_payload");
            assertThat(result.retryable()).isFalse();
        });
        assertThat(count("core.identity_record") + count("core.identity_choice")).isZero();
        assertThat(inbox.receive("other", event("other", "identity.account.erased", "account", ALICE, false,
                json().put("subject", ALICE), T1)).code()).isEqualTo("source_not_allowed");
    }

    /** A failure half way leaves no trace, and the same event is applied when delivered again. */
    @Test
    void aFailedApplicationRollsBackAndRecovers() {
        var withdrawal = event("home", "identity.consent.recorded", "consent", ALICE, false,
                consent(ALICE, "CLIENT", false, T1), Instant.now());
        ADMIN.execute("REVOKE INSERT ON core.global_state FROM platform_core_app");
        try {
            assertThat(inbox.receive("home", withdrawal).retryable()).isTrue();
            assertThat(count("core.identity_choice") + count("core.global_inbox")).isZero();
        } finally {
            ADMIN.execute("GRANT INSERT ON core.global_state TO platform_core_app");
        }
        assertThat(inbox.receive("home", withdrawal).status()).isEqualTo(Delivery.Status.APPLIED);
        assertThat(inbox.receive("home", withdrawal).status()).isEqualTo(Delivery.Status.DUPLICATE);
    }

    @Test
    void factsAreAppendOnlyAndTheStagingCopyCannotBeRead() {
        consents("home", consent(ALICE, "CLIENT", true, T1));
        JdbcTemplate runtime = app;
        for (String forbidden : List.of("UPDATE identity_choice SET allowed = false",
                "DELETE FROM identity_choice", "SELECT * FROM public.global_entity_copy",
                "DELETE FROM identity_erasure", "SELECT identity_copy_expire(interval '0')")) {
            assertThatThrownBy(() -> runtime.execute(forbidden)).as(forbidden)
                    .isInstanceOf(org.springframework.dao.DataAccessException.class);
        }
    }
}
