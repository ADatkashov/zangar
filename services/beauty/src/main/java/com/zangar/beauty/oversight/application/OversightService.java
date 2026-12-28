package com.zangar.beauty.oversight.application;

import com.zangar.beauty.oversight.domain.ControlPartner;
import com.zangar.beauty.oversight.domain.ControlPartnerDetail;
import com.zangar.beauty.oversight.domain.ControlSummary;
import com.zangar.beauty.oversight.infrastructure.OversightRepository;
import com.zangar.beauty.web.ApiException;
import com.zangar.beauty.web.PageQuery;
import com.zangar.beauty.web.PageResult;
import java.time.Clock;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Control directory and dashboard. */
@Service
public class OversightService {
    private static final int DEFAULT_PERIOD_DAYS = 30;
    private static final int MAX_PERIOD_DAYS = 366;

    private final OversightRepository repository;
    private final Clock clock;

    OversightService(OversightRepository repository, Clock clock) {
        this.repository = repository;
        this.clock = clock;
    }

    @Transactional(readOnly = true)
    public PageResult<ControlPartner> partners(String city, Boolean suspended, String query, PageQuery page) {
        return page.result(repository.countPartners(city, suspended, query),
                repository.partners(city, suspended, query, page.size(), page.offset()));
    }

    @Transactional(readOnly = true)
    public ControlPartnerDetail partner(UUID id) {
        var partner = repository.partner(id)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "partner_not_found", "Partner not found"));
        var rating = repository.rating(id);
        return new ControlPartnerDetail(partner, repository.memberCount(id), repository.schedule(id),
                repository.specialists(id), repository.services(id), repository.statusCounts(id),
                rating.average(), rating.count());
    }

    /** Defaults to the last 30 days ending today (UTC date). */
    @Transactional(readOnly = true)
    public ControlSummary summary(LocalDate from, LocalDate to, String city) {
        LocalDate end = to != null ? to : LocalDate.now(clock);
        LocalDate start = from != null ? from : end.minusDays(DEFAULT_PERIOD_DAYS - 1L);
        if (start.isAfter(end) || ChronoUnit.DAYS.between(start, end) >= MAX_PERIOD_DAYS) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "The period must be 1..366 days");
        }
        var statuses = repository.statusCounts(start, end, city);
        var money = repository.confirmedPayments(start, end, city);
        var directory = repository.directory(city);
        return new ControlSummary(start, end, city, statuses.values().stream().mapToLong(Long::longValue).sum(),
                statuses, money.payments(), money.amountTenge(), "KZT", directory.partners(),
                directory.suspendedPartners(), directory.specialists(), directory.suspendedSpecialists(),
                directory.services(), directory.suspendedServices(), directory.unpublishedReviews());
    }
}
