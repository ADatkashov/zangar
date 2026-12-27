package com.zangar.homeservices.payments.domain;

import org.junit.jupiter.api.Test;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

/** ADR 019: ONLINE needs a configured provider and the owner's approval; the DEV/TEST mock is the only exception. */
class PaymentModesTest {
    private static PaymentProvider provider(String id) {
        PaymentProvider p = mock(PaymentProvider.class);
        when(p.id()).thenReturn(id);
        return p;
    }

    @Test void directIsAlwaysAllowed() {
        assertThat(new PaymentModes("direct", false, provider("none")).direct()).isTrue();
        assertThat(new PaymentModes(" DIRECT ", true, provider("somepsp")).mode()).isEqualTo("direct");
    }

    @Test void onlineNeedsARealProviderAndTheOwnersApproval() {
        assertThatThrownBy(() -> new PaymentModes("online", true, provider("none"))).isInstanceOf(IllegalStateException.class)
                .hasMessageContaining("provider_not_configured");
        assertThatThrownBy(() -> new PaymentModes("online", false, provider("somepsp"))).isInstanceOf(IllegalStateException.class)
                .hasMessageContaining("owner_approval_missing");
        assertThat(new PaymentModes("online", true, provider("somepsp")).direct()).isFalse();
        assertThat(new PaymentModes("online", false, provider("mock")).onlineBlockers())
                .containsExactly("provider_is_test", "owner_approval_missing");
        assertThatThrownBy(() -> new PaymentModes("card", false, provider("none"))).isInstanceOf(IllegalStateException.class);
    }
}
