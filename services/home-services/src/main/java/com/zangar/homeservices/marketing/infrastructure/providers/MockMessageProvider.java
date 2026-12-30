package com.zangar.homeservices.marketing.infrastructure.providers;

import com.zangar.homeservices.marketing.domain.providers.MessageProvider;
import com.zangar.homeservices.marketing.domain.providers.ProviderStatus;

/** Email, SMS and WhatsApp stand-in. It has no network client and no credentials, so it cannot send anything. */
final class MockMessageProvider implements MessageProvider {
    private final String key;
    private final String displayName;

    MockMessageProvider(String key, String displayName) {
        this.key = key;
        this.displayName = displayName;
    }

    @Override
    public String key() {
        return key;
    }

    @Override
    public String displayName() {
        return displayName;
    }

    @Override
    public ProviderStatus status() {
        return ProviderStatus.MOCK;
    }

    @Override
    public DeliveryResult deliver(OutboundMessage message) {
        return new DeliveryResult(Delivery.SIMULATED, "mock_provider");
    }
}
