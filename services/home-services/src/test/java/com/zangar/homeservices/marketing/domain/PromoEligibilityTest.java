package com.zangar.homeservices.marketing.domain;

import java.time.OffsetDateTime;
import java.util.UUID;
import java.util.function.LongSupplier;
import org.junit.jupiter.api.Test;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

class PromoEligibilityTest {
    private static final LongSupplier NEVER = () -> { throw new AssertionError("usage must not be read"); };

    private static PromoEligibility.Promo promo(boolean active, String audience, Integer totalLimit, Long budget) {
        return new PromoEligibility.Promo(UUID.randomUUID(), "CODE", "fixed", 500, audience, null, null, null, 0, null,
                OffsetDateTime.now().minusDays(1), OffsetDateTime.now().plusDays(1), totalLimit, 1, budget, 100, 100, "platform", 10_000, active);
    }

    private static PromoCalculator.Discount evaluate(PromoEligibility.Promo p, long others, long total, long mine) {
        return PromoEligibility.evaluate(p, "c", UUID.randomUUID(), 10_000, () -> others, () -> total, () -> mine);
    }

    private static void rejected(Runnable action, String code) {
        assertThatThrownBy(action::run).isInstanceOfSatisfying(PromoRejection.class, r -> assertThat(r.code()).isEqualTo(code));
    }

    @Test void appliesEveryLimitInOrder() {
        assertThat(evaluate(promo(true, "any", 2, 700L), 0, 1, 0).discountTenge()).isEqualTo(500);
        rejected(() -> evaluate(promo(true, "first_order", null, null), 1, 0, 0), "not_first_order");
        rejected(() -> evaluate(promo(true, "repeat_order", null, null), 0, 0, 0), "not_repeat_order");
        rejected(() -> evaluate(promo(true, "any", 2, null), 0, 2, 0), "limit_reached");
        rejected(() -> evaluate(promo(true, "any", null, null), 0, 0, 1), "user_limit_reached");
        rejected(() -> evaluate(promo(true, "any", null, 699L), 0, 0, 0), "budget_exhausted");
    }

    @Test void usageIsNotReadForAnInactiveCode() {
        rejected(() -> PromoEligibility.evaluate(promo(false, "any", 1, null), "c", null, 10_000, NEVER, NEVER, NEVER), "inactive");
    }
}
