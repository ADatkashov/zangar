package com.zangar.homeservices;

import com.zangar.homeservices.realtime.domain.RealtimeEvent;
import com.zangar.homeservices.realtime.domain.Viewer;
import java.time.Instant;
import java.util.Set;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import static org.assertj.core.api.Assertions.assertThat;

/** The visibility rule on its own: every app sees only through its own keys. */
class RealtimeViewerTest {
    private final UUID partner = UUID.randomUUID(), specialist = UUID.randomUUID(), former = UUID.randomUUID();

    private RealtimeEvent event(String topic, String direct, String apps, String permission) {
        return new RealtimeEvent(1, 1, topic, "x", UUID.randomUUID(), null,
                new RealtimeEvent.Routing("client-1", partner, specialist, former, direct, apps, permission), Instant.EPOCH);
    }

    @Test void clientSeesOnlyTheirOwn() {
        assertThat(Viewer.client("client-1").sees(event("order", null, null, null))).isTrue();
        assertThat(Viewer.client("client-2").sees(event("order", null, null, "ANY"))).isFalse();
    }

    @Test void staffSeeOnlyOrdersOfTheirSpecialistAndOtherCompaniesSeeNothing() {
        var order = event("order", null, null, null);
        assertThat(Viewer.business("o", partner, true, null).sees(order)).isTrue();
        assertThat(Viewer.business("s", partner, false, specialist).sees(order)).isTrue();
        assertThat(Viewer.business("s", partner, false, UUID.randomUUID()).sees(order)).isFalse();
        assertThat(Viewer.business("s", partner, false, null).sees(order)).isFalse();
        assertThat(Viewer.business("o", UUID.randomUUID(), true, null).sees(order)).isFalse();
    }

    @Test void theSpecialistAndTheFormerOneSeeTheOrderButNoLocationFeed() {
        assertThat(Viewer.pro("p", specialist).sees(event("order", null, null, null))).isTrue();
        assertThat(Viewer.pro("p", former).sees(event("order", null, null, null))).isTrue();
        assertThat(Viewer.pro("p", UUID.randomUUID()).sees(event("order", null, null, null))).isFalse();
        assertThat(Viewer.pro("p", null).sees(event("order", null, null, null))).isFalse();
        assertThat(Viewer.pro("p", specialist).sees(event("location", null, null, null))).isFalse();
    }

    @Test void operatorsNeedTheEventsPermission() {
        var finance = Viewer.control("f", Set.of("FINANCE_READ"));
        assertThat(finance.sees(event("chat", null, null, "DISPUTES_RESOLVE"))).isFalse();
        assertThat(finance.sees(event("chat", null, null, "ANY"))).isTrue();
        assertThat(finance.sees(event("order", null, null, null))).isFalse();
    }

    @Test void aControlSessionWithoutAnOperatorAssignmentHearsNothing() {
        var unassigned = Viewer.control("u", Set.of());
        assertThat(unassigned.sees(event("chat", null, null, "ANY"))).isFalse();
        assertThat(unassigned.sees(event("order", null, null, "ORDERS_READ"))).isFalse();
    }

    @Test void aDirectSignalIsForThatPersonInThoseAppsOnly() {
        var read = event("notification", "me", "client", null);
        assertThat(Viewer.client("me").sees(read)).isTrue();
        assertThat(Viewer.pro("me", null).sees(read)).isFalse();
        assertThat(Viewer.client("you").sees(read)).isFalse();
    }
}
