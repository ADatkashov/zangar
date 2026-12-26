package com.zangar.homeservices.specialists.application;

import org.junit.jupiter.api.Test;
import org.springframework.mock.env.MockEnvironment;
import static org.junit.jupiter.api.Assertions.assertThrows;

class InviteNotifierProdTest {
    @Test
    void theMockInviteNeverStartsUnderProd() {
        var prod = new MockEnvironment();
        prod.setActiveProfiles("prod");
        var config = new InviteNotifierConfig();
        assertThrows(IllegalStateException.class, () -> config.inviteNotifier(prod, "mock"));
        assertThrows(IllegalStateException.class, () -> config.inviteNotifier(prod, "other"));
    }
}
