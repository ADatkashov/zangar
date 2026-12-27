package com.zangar.homeservices.tracking.application.pro;

import com.zangar.homeservices.specialists.application.SpecialistAccess;
import com.zangar.homeservices.tracking.infrastructure.LocationRepository;
import com.zangar.homeservices.web.ApiException;
import java.time.Clock;
import java.time.Duration;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** A specialist shares where they are only for their own order and only while on the way to it. */
@Service
public class ProLocationService {
    /** Faster updates are accepted and ignored: the app need not know the server's budget. */
    static final Duration MIN_INTERVAL = Duration.ofSeconds(5);

    private final LocationRepository locations;
    private final SpecialistAccess specialists;
    private final Clock clock;

    ProLocationService(LocationRepository locations, SpecialistAccess specialists, Clock clock) {
        this.locations = locations;
        this.specialists = specialists;
        this.clock = clock;
    }

    @Transactional
    public void share(String subject, UUID bookingId, double latitude, double longitude, Integer accuracyMeters) {
        UUID specialist = specialists.specialist(subject);
        requireOnTheWay(bookingId, specialist);
        locations.upsert(bookingId, specialist, latitude, longitude, accuracyMeters, clock.instant(), MIN_INTERVAL);
    }

    /** Switching sharing off removes the point at once. */
    @Transactional
    public void stop(String subject, UUID bookingId) {
        locations.delete(bookingId, specialists.specialist(subject));
    }

    private void requireOnTheWay(UUID bookingId, UUID specialist) {
        String status = locations.lockedStatus(bookingId, specialist)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "job_not_found", "Job not found"));
        if (!"en_route".equals(status)) {
            throw new ApiException(HttpStatus.CONFLICT, "not_en_route", "Location is shared only on the way to the order");
        }
    }
}
