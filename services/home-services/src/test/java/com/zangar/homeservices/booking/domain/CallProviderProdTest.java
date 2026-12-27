package com.zangar.homeservices.booking.domain;

import org.junit.jupiter.api.Test;
import org.springframework.mock.env.MockEnvironment;
import static org.junit.jupiter.api.Assertions.assertThrows;

class CallProviderProdTest {
    @Test
    void theMockCallNeverStartsUnderProd() {
        var prod = new MockEnvironment();
        prod.setActiveProfiles("prod");
        var config = new CallProviderConfig();
        assertThrows(IllegalStateException.class, () -> config.callProvider(prod, "mock"));
        assertThrows(IllegalStateException.class, () -> config.callProvider(prod, "other"));
    }
}
