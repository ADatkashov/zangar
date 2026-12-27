package com.zangar.beauty.notifications.domain;

import java.util.UUID;

/** Push device registration; the token never appears in logs. */
public record Device(String app, UUID installationId, String platform, String token, String locale) {
    @Override public String toString() { return "Device[redacted]"; }
}
