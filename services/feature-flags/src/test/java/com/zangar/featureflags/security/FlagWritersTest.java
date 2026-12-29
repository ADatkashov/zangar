package com.zangar.featureflags.security;

import static org.assertj.core.api.Assertions.assertThat;

import java.util.List;
import org.junit.jupiter.api.Test;
import org.springframework.security.authentication.TestingAuthenticationToken;

class FlagWritersTest {
    @Test
    void nothingConfiguredAllowsNobody() {
        for (List<String> empty : List.of(List.<String>of(), List.of("", "  "))) {
            FlagWriters writers = new FlagWriters(empty);
            assertThat(writers.allows(new TestingAuthenticationToken("ctl-1", null))).isFalse();
            assertThat(writers.allows(new TestingAuthenticationToken("", null))).isFalse();
            assertThat(writers.allows(null)).isFalse();
        }
    }
}
