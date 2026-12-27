package com.zangar.homeservices.tracking.application.client;

import com.zangar.homeservices.booking.application.BookingAccess;
import com.zangar.homeservices.tracking.application.LocationViews;
import java.util.UUID;
import org.springframework.stereotype.Service;

@Service
public class ClientLocationService {
    private final BookingAccess bookings;
    private final LocationViews locations;

    ClientLocationService(BookingAccess bookings, LocationViews locations) {
        this.bookings = bookings;
        this.locations = locations;
    }

    public LocationViews.LocationView location(String consumer, UUID bookingId) {
        bookings.consumerBooking(consumer, bookingId);
        return locations.of(bookingId);
    }
}
