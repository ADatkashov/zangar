package com.zangar.homeservices.analytics.application;

import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.api.Test;

class ConversionRateTest {
    @Test void conversionIsReportedOnlyWhenTheViewsCoverTheRequests() {
        assertThat(RetentionService.conversionBps(1, 4)).isEqualTo(2_500L);
        assertThat(RetentionService.conversionBps(4, 4)).isEqualTo(10_000L);
        assertThat(RetentionService.conversionBps(0, 4)).isZero();
        assertThat(RetentionService.conversionBps(0, 0)).isNull();
        assertThat(RetentionService.conversionBps(206, 5)).isNull();
    }
}
