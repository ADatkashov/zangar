package com.zangar.homeservices.tracking.application;

import com.zangar.homeservices.tracking.infrastructure.LocationRepository;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.UUID;
import org.springframework.stereotype.Component;

/** The specialist's latest point for one order, once the caller's right to the order has been checked. */
@Component
public class LocationViews {
    /** A point older than this no longer says where anybody is. */
    static final Duration STALE = Duration.ofMinutes(10);

    public record LocationView(boolean sharing, Double latitude, Double longitude, Integer accuracyMeters, Instant recordedAt) {
        static final LocationView NONE = new LocationView(false, null, null, null, null);
    }

    private final LocationRepository locations;
    private final Clock clock;

    LocationViews(LocationRepository locations, Clock clock) {
        this.locations = locations;
        this.clock = clock;
    }

    public LocationView of(UUID bookingId) {
        return locations.onTheWay(bookingId, clock.instant().minus(STALE))
                .map(p -> new LocationView(true, p.latitude(), p.longitude(), p.accuracyMeters(), p.recordedAt()))
                .orElse(LocationView.NONE);
    }
}
