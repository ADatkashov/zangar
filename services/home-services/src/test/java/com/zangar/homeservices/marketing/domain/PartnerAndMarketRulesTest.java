package com.zangar.homeservices.marketing.domain;

import com.zangar.homeservices.marketing.domain.PartnerFunnel.Stage;
import java.time.LocalDate;
import org.junit.jupiter.api.Test;
import static org.assertj.core.api.Assertions.assertThat;

class PartnerAndMarketRulesTest {
    private static final LocalDate TODAY = LocalDate.of(2026, 6, 1);

    @Test void funnelMovesForwardOneStepBackToLostAndReopens() {
        assertThat(PartnerFunnel.canMove(Stage.NEW_LEAD, Stage.INTERESTED)).isTrue();
        assertThat(PartnerFunnel.canMove(Stage.INTERESTED, Stage.CONTACTED)).isTrue();
        assertThat(PartnerFunnel.canMove(Stage.INTERESTED, Stage.NEW_LEAD)).isFalse();
        assertThat(PartnerFunnel.canMove(Stage.ACTIVE, Stage.LOST)).isTrue();
        assertThat(PartnerFunnel.canMove(Stage.LOST, Stage.CONTACTED)).isTrue();
        assertThat(PartnerFunnel.canMove(Stage.LOST, Stage.ACTIVE)).isFalse();
        assertThat(PartnerFunnel.canMove(Stage.NEW_LEAD, Stage.NEW_LEAD)).isFalse();
    }

    @Test void suggestionFollowsPlatformRecordsAndNeverClaimsRetention() {
        assertThat(PartnerFunnel.suggest(null, false, false, false)).isNull();
        assertThat(PartnerFunnel.suggest("REJECTED", false, false, false)).isNull();
        assertThat(PartnerFunnel.suggest("DRAFT", false, false, false)).isEqualTo(Stage.REGISTERED);
        assertThat(PartnerFunnel.suggest("UNDER_REVIEW", false, false, false)).isEqualTo(Stage.ONBOARDING);
        assertThat(PartnerFunnel.suggest(null, true, true, false)).isEqualTo(Stage.ONBOARDING);
        assertThat(PartnerFunnel.suggest("ACTIVE", true, true, true)).isEqualTo(Stage.ACTIVE);
    }

    @Test void retentionDefaultsAndIsBounded() {
        assertThat(PartnerLeadRules.retention(null, TODAY)).isEqualTo(TODAY.plusMonths(12));
        assertThat(PartnerLeadRules.retention(TODAY, TODAY)).isNull();
        assertThat(PartnerLeadRules.retention(TODAY.plusMonths(37), TODAY)).isNull();
    }

    @Test void factNeedsSourceAndDateAndIsNeverAiOrAnOpinion() {
        String url = "https://example.kz/tariffs";
        assertThat(violation("tariff", "confirmed_fact", "manual", null, TODAY)).isEqualTo("fact_requires_source");
        assertThat(violation("tariff", "confirmed_fact", "manual", url, null)).isEqualTo("fact_requires_source");
        assertThat(violation("tariff", "confirmed_fact", "ai", url, TODAY)).isEqualTo("not_a_fact");
        assertThat(violation("opportunity", "confirmed_fact", "manual", url, TODAY)).isEqualTo("not_a_fact");
        assertThat(violation("tariff", "assumption", "ai", null, null)).isNull();
        assertThat(violation("tariff", "assumption", "manual", "javascript:alert(1)", null)).isEqualTo("invalid_source_url");
        assertThat(violation("tariff", "confirmed_fact", "manual", url, TODAY.plusDays(1))).isEqualTo("invalid_retrieved_date");
        assertThat(violation("tariff", "confirmed_fact", "manual", url, TODAY)).isNull();
    }

    private static String violation(String category, String kind, String origin, String url, LocalDate date) {
        return MarketObservationRules.violation(category, kind, origin, url, date, TODAY);
    }
}
