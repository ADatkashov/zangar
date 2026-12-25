package com.zangar.homeservices.partners.application;

import com.zangar.homeservices.booking.application.BookingAccess;
import com.zangar.homeservices.partners.application.PartnerDtos.*;
import com.zangar.homeservices.partners.infrastructure.PartnerStatsRepository;
import com.zangar.homeservices.web.ApiException;
import java.time.LocalDate;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class PartnerStatsService {
    private final BookingAccess access;
    private final PartnerStatsRepository repo;

    public PartnerStatsService(BookingAccess access, PartnerStatsRepository repo) {
        this.access = access;
        this.repo = repo;
    }

    @Transactional(readOnly = true, isolation = org.springframework.transaction.annotation.Isolation.REPEATABLE_READ)
    public TeamStatsView teamStats(String subject, String from, String to) {
        UUID company = access.partner(subject, com.zangar.homeservices.partners.domain.Permission.BOOKINGS_READ_ALL);
        if (from != null && to != null && from.matches("[0-9]{4}-[0-9]{2}-[0-9]{2}") && to.matches("[0-9]{4}-[0-9]{2}-[0-9]{2}")) {
            try {
                LocalDate start = LocalDate.parse(from);
                LocalDate end = LocalDate.parse(to);
                if (start.getYear() > 0 && !end.isBefore(start) && end.isBefore(start.plusDays(366))) {
                    return repo.teamStats(company, start, end.plusDays(1));
                }
            } catch (java.time.format.DateTimeParseException ignored) {
                // Invalid calendar date uses the same public range error.
            }
        }
        throw new ApiException(HttpStatus.BAD_REQUEST, "invalid_period", "Select 1 to 366 days inclusive");
    }

    /** Aggregates of one own specialist; another tenant's specialist is indistinguishable from a missing one. */
    public SpecialistStatsView specialistStats(String subject, UUID specialistId) {
        return repo.specialistStats(access.partner(subject, com.zangar.homeservices.partners.domain.Permission.BOOKINGS_READ_ALL), specialistId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "specialist_not_found", "Specialist not found"));
    }

    /** Order counters of one own service; another tenant's service is indistinguishable from a missing one. */
    public ServiceStatsView serviceStats(String subject, UUID offerId) {
        return repo.serviceStats(access.partner(subject, com.zangar.homeservices.partners.domain.Permission.BOOKINGS_READ_ALL), offerId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found"));
    }
}
