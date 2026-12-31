package com.zangar.beauty.promo;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.zangar.beauty.promo.domain.PromoCalculator;
import com.zangar.beauty.promo.domain.PromoRejection;
import org.junit.jupiter.api.Test;

class PromoCalculatorTest {
    private static PromoCalculator.Discount compute(String kind, long value, int shareBps, long amount) {
        return PromoCalculator.compute(new PromoCalculator.Rule(kind, value, 0, null, shareBps), amount);
    }

    @Test
    void percentRoundsDownAndTheSplitAlwaysSumsToTheDiscount() {
        var shared = compute("percent", 15, 3333, 999);
        assertThat(shared.discountTenge()).isEqualTo(149);
        assertThat(shared.platformFundedTenge()).isEqualTo(49);
        assertThat(shared.businessFundedTenge()).isEqualTo(100);
        assertThat(shared.payableTenge()).isEqualTo(850);
    }

    @Test
    void aVisitNeverBecomesFree() {
        assertThat(compute("fixed", 10_000, 0, 5_000).payableTenge()).isEqualTo(PromoCalculator.MIN_PAYABLE_TENGE);
        assertThatThrownBy(() -> compute("fixed", 100, 0, 1)).isInstanceOf(PromoRejection.class);
    }
}
