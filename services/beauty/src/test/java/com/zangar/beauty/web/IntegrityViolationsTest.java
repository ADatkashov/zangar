package com.zangar.beauty.web;

import static org.assertj.core.api.Assertions.assertThat;

import java.sql.SQLException;
import org.junit.jupiter.api.Test;

class IntegrityViolationsTest {
    private static SQLException violation(String constraint) {
        return new SQLException("ERROR: violates constraint \"" + constraint + "\"", "23505");
    }

    @Test
    void knownConstraintsAreNamedAndUnknownOnesAreNotGuessed() {
        assertThat(IntegrityViolations.describe(violation("partner_member_pkey")))
                .get().extracting(ApiException::code).isEqualTo("partner_member_exists");
        assertThat(IntegrityViolations.describe(violation("some_other_key"))).isEmpty();
        assertThat(IntegrityViolations.describe(new SQLException("boom", "08006"))).isEmpty();
    }
}
