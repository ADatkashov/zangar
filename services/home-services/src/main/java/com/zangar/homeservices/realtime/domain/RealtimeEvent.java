package com.zangar.homeservices.realtime.domain;

import java.time.Instant;
import java.util.UUID;

/**
 * One committed change. The routing keys (subjects, tenant, specialists, operator permission) decide who is told and are
 * never sent to anyone; the client receives only {@link Signal}.
 */
public record RealtimeEvent(long id, long tx, String topic, String action, UUID bookingId, UUID targetId, Routing routing,
                            Instant occurredAt) {
    public record Routing(String clientSubject, UUID partnerId, UUID specialistId, UUID formerSpecialistId,
                          String directSubject, String directApps, String controlPermission) {}

    /** What goes over the wire: "re-read this". */
    public record Signal(long id, String topic, String action, UUID bookingId, UUID targetId, Instant occurredAt) {}

    public Signal signal() { return new Signal(id, topic, action, bookingId, targetId, occurredAt); }
}
