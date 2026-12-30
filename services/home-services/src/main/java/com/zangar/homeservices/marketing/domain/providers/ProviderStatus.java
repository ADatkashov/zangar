package com.zangar.homeservices.marketing.domain.providers;

/** How a provider is wired. No marketing provider has a real adapter; only push can be connected, through the Notification path. */
public enum ProviderStatus {
    /** An offline adapter answers: nothing leaves the service. */
    MOCK,
    /** Delivery exists for this channel (FCM push of the Notification module). */
    CONNECTED,
    /** Nothing is configured in this environment. */
    NOT_CONNECTED
}
