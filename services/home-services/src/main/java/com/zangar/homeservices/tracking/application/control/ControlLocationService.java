package com.zangar.homeservices.tracking.application.control;

import com.zangar.homeservices.tracking.application.LocationViews;
import java.util.UUID;
import org.springframework.stereotype.Service;

@Service
public class ControlLocationService {
    private final LocationViews locations;

    ControlLocationService(LocationViews locations) { this.locations = locations; }

    public LocationViews.LocationView location(UUID bookingId) {
        return locations.of(bookingId);
    }
}
