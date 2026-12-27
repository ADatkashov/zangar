package com.zangar.homeservices.booking.application;

import java.util.List;

/** Control events feed views. Language-neutral codes only; no personal data or order content. */
public final class EventsDtos {
    private EventsDtos() {}

    public record PlatformEvent(String id, String kind, String code, String severity, String refId, String at) {}

    public record EventCounts(long critical, long warning, long confirmation, long info) {}

    public record EventPage(long total, EventCounts counts, List<PlatformEvent> items) {}
}
