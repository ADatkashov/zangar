package com.zangar.homeservices.partners.application;

import com.zangar.homeservices.partners.domain.Permission;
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
    private final PartnerAccess partners;
    private final PartnerStatsRepository repo;

    public PartnerStatsService(PartnerAccess partners, PartnerStatsRepository repo) {
        this.partners = partners;
        this.repo = repo;
    }

    @Transactional(readOnly = true, isolation = org.springframework.transaction.annotation.Isolation.REPEATABLE_READ)
    public TeamStatsView teamStats(String subject, String from, String to) {
        var member = partners.permitted(subject, Permission.BOOKINGS_READ_ALL);
        UUID company = member.partnerId();
        boolean money = PartnerAccess.allows(member.role(), Permission.FINANCE_READ);
        if (from != null && to != null && from.matches("[0-9]{4}-[0-9]{2}-[0-9]{2}") && to.matches("[0-9]{4}-[0-9]{2}-[0-9]{2}")) {
            try {
                LocalDate start = LocalDate.parse(from);
                LocalDate end = LocalDate.parse(to);
                if (start.getYear() > 0 && !end.isBefore(start) && end.isBefore(start.plusDays(366))) {
                    TeamStatsView stats = repo.teamStats(company, start, end.plusDays(1));
                    return money ? stats : stats.withoutRevenue();
                }
            } catch (java.time.format.DateTimeParseException ignored) {
                // Invalid calendar date uses the same public range error.
            }
        }
        throw new ApiException(HttpStatus.BAD_REQUEST, "invalid_period", "Select 1 to 366 days inclusive");
    }

    /** Aggregates of one own specialist; another tenant's specialist is indistinguishable from a missing one. */
    public SpecialistStatsView specialistStats(String subject, UUID specialistId) {
        return repo.specialistStats(partners.require(subject, Permission.BOOKINGS_READ_ALL), specialistId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "specialist_not_found", "Specialist not found"));
    }

    /** Order counters of one own service; another tenant's service is indistinguishable from a missing one. */
    public ServiceStatsView serviceStats(String subject, UUID offerId) {
        return repo.serviceStats(partners.require(subject, Permission.BOOKINGS_READ_ALL), offerId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found"));
    }
}
