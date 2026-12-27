package com.zangar.homeservices.tracking.application.business;

import com.zangar.homeservices.booking.application.BookingAccess;
import com.zangar.homeservices.tracking.application.LocationViews;
import java.util.UUID;
import org.springframework.stereotype.Service;

@Service
public class BusinessLocationService {
    private final BookingAccess bookings;
    private final LocationViews locations;

    BusinessLocationService(BookingAccess bookings, LocationViews locations) {
        this.bookings = bookings;
        this.locations = locations;
    }

    /** Company-wide roles see every order of the company, STAFF only their own. */
    public LocationViews.LocationView location(String subject, UUID bookingId) {
        bookings.readableBooking(subject, bookingId);
        return locations.of(bookingId);
    }
}
