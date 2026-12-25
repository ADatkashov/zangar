package com.zangar.homeservices.notifications.application;

import java.util.UUID;

/** Push device registration and per-application preferences. */
public final class DeviceModels {
    private DeviceModels() {}

    public record Device(String app, UUID installationId, String platform, String token, String locale) {
        @Override public String toString() { return "Device[redacted]"; }
    }
    public record Preferences(Boolean pushEnabled, Boolean hideDetails, Boolean ordersEnabled, Boolean remindersEnabled,
                       Boolean supportEnabled) {}
}
