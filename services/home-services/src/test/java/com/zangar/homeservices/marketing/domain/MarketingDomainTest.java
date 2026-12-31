package com.zangar.homeservices.marketing.domain;

import java.util.List;
import java.util.Map;
import org.junit.jupiter.api.Test;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

/** Pure domain rules: money, campaign lifecycle and the event catalog. No Spring, no database. */
class MarketingDomainTest {
    private static PromoCalculator.Rule percent(long v, long min, Long max, int shareBps) {
        return new PromoCalculator.Rule("percent", v, min, max, shareBps);
    }

    @Test void percentRoundsDownAndNeverUsesFloatingPoint() {
        assertThat(PromoCalculator.compute(percent(15, 0, null, 10_000), 10_001).discountTenge()).isEqualTo(1_500);
        assertThat(PromoCalculator.compute(percent(33, 0, null, 10_000), 999).discountTenge()).isEqualTo(329);
        // a very large order does not overflow (long maths)
        assertThat(PromoCalculator.compute(percent(10, 0, null, 10_000), 9_000_000_000L).discountTenge()).isEqualTo(900_000_000L);
    }

    @Test void maxDiscountCapsAndPayableStaysPositive() {
        assertThat(PromoCalculator.compute(percent(50, 0, 2_000L, 10_000), 10_000).discountTenge()).isEqualTo(2_000);
        var fixed = new PromoCalculator.Rule("fixed", 5_000, 0, null, 10_000);
        var d = PromoCalculator.compute(fixed, 3_000);
        assertThat(d.payableTenge()).isEqualTo(PromoCalculator.MIN_PAYABLE_TENGE);
        assertThat(d.discountTenge() + d.payableTenge()).isEqualTo(3_000);
    }

    @Test void fundingSplitAlwaysSumsToTheDiscount() {
        for (int share : new int[] {0, 1, 3_333, 5_000, 9_999, 10_000}) {
            for (long amount : new long[] {101, 9_999, 12_345, 777_777}) {
                var d = PromoCalculator.compute(new PromoCalculator.Rule("fixed", 1_001, 0, null, share), amount);
                assertThat(d.platformFundedTenge() + d.partnerFundedTenge()).isEqualTo(d.discountTenge());
                assertThat(d.platformFundedTenge()).isEqualTo(d.discountTenge() * share / 10_000);
            }
        }
    }

    @Test void rejectsBelowMinimumAndEmptyOrders() {
        var r = new PromoCalculator.Rule("fixed", 100, 5_000, null, 10_000);
        assertThatThrownBy(() -> PromoCalculator.compute(r, 4_999)).isInstanceOf(PromoRejection.class)
                .extracting(e -> ((PromoRejection) e).code()).isEqualTo("min_order");
        assertThatThrownBy(() -> PromoCalculator.compute(r, 0)).isInstanceOf(PromoRejection.class);
        assertThatThrownBy(() -> PromoCalculator.compute(new PromoCalculator.Rule("bogus", 1, 0, null, 10_000), 100))
                .isInstanceOf(PromoRejection.class);
    }

    @Test void campaignLifecycleFollowsTheDocumentedGraph() {
        assertThat(CampaignStateMachine.next("DRAFT", "schedule", "approved")).isEqualTo("SCHEDULED");
        assertThat(CampaignStateMachine.next("SCHEDULED", "launch", "approved")).isEqualTo("ACTIVE");
        assertThat(CampaignStateMachine.next("ACTIVE", "pause", "approved")).isEqualTo("PAUSED");
        assertThat(CampaignStateMachine.next("PAUSED", "resume", "approved")).isEqualTo("ACTIVE");
        assertThat(CampaignStateMachine.next("ACTIVE", "complete", "approved")).isEqualTo("COMPLETED");
        assertThat(CampaignStateMachine.next("COMPLETED", "archive", "approved")).isEqualTo("ARCHIVED");
        assertThat(CampaignStateMachine.next("DRAFT", "cancel", "not_submitted")).isEqualTo("CANCELLED");
        assertThat(CampaignStateMachine.next("SCHEDULED", "fail", "approved")).isEqualTo("FAILED");
    }

    @Test void campaignCannotSkipApprovalOrStates() {
        for (String approval : new String[] {"not_submitted", "pending", "rejected"}) {
            assertThatThrownBy(() -> CampaignStateMachine.next("DRAFT", "schedule", approval)).isInstanceOf(IllegalStateException.class);
        }
        assertThatThrownBy(() -> CampaignStateMachine.next("DRAFT", "launch", "approved")).isInstanceOf(IllegalStateException.class);
        assertThatThrownBy(() -> CampaignStateMachine.next("ARCHIVED", "resume", "approved")).isInstanceOf(IllegalStateException.class);
        assertThatThrownBy(() -> CampaignStateMachine.next("ACTIVE", "archive", "approved")).isInstanceOf(IllegalStateException.class);
        assertThatThrownBy(() -> CampaignStateMachine.next("DRAFT", "teleport", "approved")).isInstanceOf(IllegalArgumentException.class);
        assertThat(CampaignStateMachine.editable("ACTIVE")).isFalse();
        assertThat(CampaignStateMachine.editable("DRAFT")).isTrue();
    }

    @Test void eventCatalogCoversTheRequiredEventsAndDropsUnknownProps() {
        for (String name : new String[] {"app_open", "registration_completed", "service_viewed", "banner_impression", "banner_clicked",
                "campaign_viewed", "promotion_viewed", "promo_code_applied", "promo_code_rejected", "referral_link_opened",
                "referral_registered", "referral_qualified", "referral_rewarded", "booking_started", "booking_completed", "order_paid",
                "order_completed", "order_cancelled", "order_refunded", "repeat_order", "push_opened", "marketing_opt_out"}) {
            assertThat(MarketingEvents.find(name)).as(name).isNotNull();
        }
        // money and order facts are backend-owned: a client cannot report them
        assertThat(MarketingEvents.clientReportable("order_paid")).isFalse();
        assertThat(MarketingEvents.clientReportable("promo_code_applied")).isFalse();
        assertThat(MarketingEvents.clientReportable("banner_clicked")).isTrue();
        var def = MarketingEvents.find("banner_clicked");
        Map<String, Object> clean = MarketingEvents.sanitize(def, Map.of("banner", "b1", "phone", "+7700", "variant", "A", "slot", Map.of("x", 1)));
        assertThat(clean).containsOnlyKeys("banner", "variant");
        assertThat(MarketingEvents.sanitize(def, Map.of("banner", "8-701-123-45-67", "variant", "2026-12-29"))).containsOnlyKeys("variant");
    }

    @Test void severalQuietWindowsAreWaitedOutTogether() {
        var night = new QuietHours.Window(1260, 540);
        var morning = new QuietHours.Window(500, 600);
        assertThat(QuietHours.minutesUntilAllEnd(List.of(night, morning), 1300)).isEqualTo(740);
        assertThat(QuietHours.minutesUntilAllEnd(List.of(night, morning), 550)).isEqualTo(50);
        assertThat(QuietHours.minutesUntilAllEnd(List.of(night, morning), 700)).isZero();
        assertThat(QuietHours.minutesUntilAllEnd(List.of(night, new QuietHours.Window(0, 0)), 700)).isZero();
        assertThat(QuietHours.minutesUntilAllEnd(List.of(night, new QuietHours.Window(480, 1300)), 0)).isEqualTo(1440);
    }
}
