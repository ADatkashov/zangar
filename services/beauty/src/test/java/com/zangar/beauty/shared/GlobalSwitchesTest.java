package com.zangar.beauty.shared;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import org.junit.jupiter.api.Test;

class GlobalSwitchesTest {
    @Test
    void everythingIsOffByDefaultAndEachPartNeedsTheChannel() {
        GlobalSwitches audit = new GlobalSwitches(true, false, false, false);
        assertThat(audit.identity() || audit.companies() || audit.cities()).isFalse();
        assertThatThrownBy(() -> new GlobalSwitches(false, true, false, false)).isInstanceOf(IllegalStateException.class);
        assertThatThrownBy(() -> new GlobalSwitches(false, false, true, false)).isInstanceOf(IllegalStateException.class);
        assertThatThrownBy(() -> new GlobalSwitches(false, false, false, true)).isInstanceOf(IllegalStateException.class);
    }
}
