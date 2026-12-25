package com.zangar.homeservices.payments.domain;

import java.util.ArrayList;
import java.util.List;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

/**
 * DIRECT (client pays the business outside ZANGAR) or ONLINE (a PSP moves the money). ONLINE needs a configured
 * provider and, for anything but the DEV/TEST mock, the owner's explicit approval; otherwise startup fails.
 */
@Component
public class PaymentModes {
    public static final String DIRECT = "direct";
    public static final String ONLINE = "online";

    private final String mode;
    private final String provider;
    private final boolean approved;

    PaymentModes(@Value("${zangar.payments.mode:direct}") String mode,
                 @Value("${zangar.payments.online-approved:false}") boolean approved, PaymentProvider provider) {
        this.mode = mode.strip().toLowerCase(java.util.Locale.ROOT);
        this.provider = provider.id();
        this.approved = approved;
        if (!DIRECT.equals(this.mode) && !ONLINE.equals(this.mode)) {
            throw new IllegalStateException("zangar.payments.mode must be direct or online");
        }
        if (ONLINE.equals(this.mode) && !"mock".equals(this.provider) && !onlineBlockers().isEmpty()) {
            throw new IllegalStateException("Online payments need a configured provider and owner approval: " + onlineBlockers());
        }
    }

    public String mode() {
        return mode;
    }

    public boolean direct() {
        return DIRECT.equals(mode);
    }

    public String provider() {
        return provider;
    }

    /** Why production could not be switched to ONLINE today. */
    public List<String> onlineBlockers() {
        var blockers = new ArrayList<String>();
        if ("none".equals(provider)) blockers.add("provider_not_configured");
        if ("mock".equals(provider)) blockers.add("provider_is_test");
        if (!approved) blockers.add("owner_approval_missing");
        return blockers;
    }
}
