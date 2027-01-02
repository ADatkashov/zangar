package com.zangar.homeservices.marketing.domain.providers;

/** How a provider is wired. A real adapter answers only when its integration is enabled and fully configured. */
public enum ProviderStatus {
    /** An offline adapter answers: nothing leaves the service. */
    MOCK,
    /** A real adapter answers: FCM push, or an external provider configured in this environment. */
    CONNECTED,
    /** Nothing is configured in this environment. */
    NOT_CONNECTED
}
