package com.zangar.dbrouting.events;

import java.util.UUID;

/** Cross-database event. {@code payload} is JSON; {@code cityId} is null for events not owned by a city. */
public record Event(UUID id, String domain, UUID cityId, String type, String aggregateId, String payload) { }
