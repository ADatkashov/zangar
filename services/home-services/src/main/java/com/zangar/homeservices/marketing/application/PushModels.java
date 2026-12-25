package com.zangar.homeservices.marketing.application;

import java.util.UUID;

/** Results and values of the marketing push use cases. */
public final class PushModels {
    private PushModels() {}

    public record DispatchResult(int considered, int sent, int failed, int noDevice, int alreadyHandled, int deferredQuietHours, int deferredWeeklyCap) {}

    public record Report(UUID campaignId, long sent, long failed, long noDevice, long queued) {}

    public record Device(UUID id, String token, String locale) {}
}
