package com.zangar.homeservices.booking.application.control;

import com.zangar.homeservices.booking.application.Dtos.*;
import com.zangar.homeservices.booking.application.InsightsDtos.*;
import com.zangar.homeservices.booking.domain.BookingLifecycle;
import com.zangar.homeservices.booking.infrastructure.BookingRepository;
import com.zangar.homeservices.booking.infrastructure.ControlQueries;
import com.zangar.homeservices.booking.application.OrderQueryDtos.*;
import com.zangar.homeservices.partners.application.ControlPartnerService;
import com.zangar.homeservices.specialists.application.SpecialistDirectory;
import com.zangar.homeservices.web.ApiException;
import java.time.Clock;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Control (back-office) reads over orders: history, performance, dashboard, clients and the audit trail of one order. */
@Service
public class ControlBookingService {
    private final BookingRepository repo;
    private final ControlQueries queries;
    private final ControlPartnerService partners;
    private final SpecialistDirectory specialists;
    private final Clock clock;

    ControlBookingService(BookingRepository repo, ControlQueries queries, ControlPartnerService partners, SpecialistDirectory specialists, Clock clock) {
        this.repo = repo;
        this.queries = queries;
        this.partners = partners;
        this.specialists = specialists;
        this.clock = clock;
    }

    public ControlOrderPage orderHistory(UUID partnerId, UUID specialistId, String status, String q, int offset, int limit) {
        if ((partnerId == null) == (specialistId == null) || offset < 0 || limit < 1 || limit > 100
                || q.length() > 128 || q.indexOf(0) >= 0 || (status != null && !BookingLifecycle.STATUSES.contains(status))) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_history_filter", "Invalid order history filter");
        }
        var rows = queries.orderHistory(status, specialistId, partnerId, q.strip(), offset, limit + 1);
        return new ControlOrderPage(rows.stream().limit(limit).toList(), rows.size() > limit);
    }

    public List<ControlOrderView> controlOrders(String status, UUID specialistId) {
        if (status != null && !BookingLifecycle.STATUSES.contains(status)) throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_status", "Unknown status");
        return queries.controlOrders(status, specialistId, 200);
    }

    @Transactional(readOnly = true, isolation = org.springframework.transaction.annotation.Isolation.REPEATABLE_READ)
    public PerformanceReport performance(UUID specialistId, UUID partnerId) {
        if ((specialistId == null) == (partnerId == null)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_performance_scope", "Specify one specialist or partner");
        }
        if (specialistId != null ? !specialists.exists(specialistId) : !partners.exists(partnerId)) {
            throw new ApiException(HttpStatus.NOT_FOUND, "performance_subject_not_found", "Specialist or partner not found");
        }
        return queries.performance(specialistId, partnerId, clock.instant());
    }

    public DashboardInsights insights(int days, int ago) {
        if (days < 1 || days > 90 || ago < 0 || ago > 60) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_dashboard_period", "days must be 1-90 and ago 0-60");
        }
        return queries.insights(days, ago, clock.instant());
    }

    public DashboardSummary dashboard() { return queries.dashboard(clock.instant()); }

    public ControlClientPage clientPage(String q, String activity, String sort, int limit, int offset) {
        if (q.length() > 128 || q.indexOf(0) >= 0 || limit < 1 || limit > 100 || offset < 0
                || !Set.of("all", "active", "inactive", "recent").contains(activity)
                || !Set.of("last", "first", "orders", "name").contains(sort)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_client_filter", "Invalid client filter");
        }
        return queries.clientPage(q.strip(), activity, sort, limit, offset);
    }

    public List<ControlClientView> controlClients() { return queries.controlClients(); }

    public List<AuditEntry> audit(UUID bookingId) {
        if (!repo.bookingExists(bookingId)) throw new ApiException(HttpStatus.NOT_FOUND, "booking_not_found", "Booking request not found");
        return queries.audit(bookingId);
    }
}
