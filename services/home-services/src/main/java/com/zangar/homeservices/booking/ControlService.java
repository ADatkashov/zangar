package com.zangar.homeservices.booking;

import com.zangar.homeservices.booking.Dtos.*;
import com.zangar.homeservices.web.ApiException;
import java.time.Clock;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Control (back-office) use cases, split out of {@link BookingService}; the HTTP layer and role checks are unchanged. */
@Service
public class ControlService {
    private final BookingRepository repo;
    private final ControlQueries queries;
    private final BookingScheduleRepository schedules;
    private final SpecialistRepository specialists;
    private final Clock clock;

    ControlService(BookingRepository repo, ControlQueries queries, BookingScheduleRepository schedules, SpecialistRepository specialists, Clock clock) {
        this.repo = repo;
        this.queries = queries;
        this.schedules = schedules;
        this.specialists = specialists;
        this.clock = clock;
    }

    @Transactional
    public PartnerView createPartner(CreatePartner req) {
        try {
            return new PartnerView(repo.createPartner(req.name().strip(), req.memberSubject().strip()), req.name().strip());
        } catch (DuplicateKeyException e) {
            throw new ApiException(HttpStatus.CONFLICT, "already_linked", "The subject already belongs to a partner");
        }
    }

    @Transactional
    public SpecialistView createSpecialist(UUID partnerId, CreateSpecialist req) {
        if (!repo.partnerExists(partnerId)) throw new ApiException(HttpStatus.NOT_FOUND, "partner_not_found", "Partner not found");
        String sub = req.memberSubject() == null || req.memberSubject().isBlank() ? null : req.memberSubject().strip();
        try {
            UUID id = specialists.createSpecialist(partnerId, req.name().strip(), sub);
            return new SpecialistView(id, req.name().strip(), sub != null, true, true, null, null, null, null, null, null, false, false);
        } catch (DuplicateKeyException e) {
            throw new ApiException(HttpStatus.CONFLICT, "already_linked", "The subject already belongs to a specialist");
        }
    }


    public List<ControlPartnerView> controlPartners() { return queries.controlPartners(); }

    public List<SpecialistView> controlSpecialists(UUID partnerId) {
        if (!repo.partnerExists(partnerId)) throw new ApiException(HttpStatus.NOT_FOUND, "partner_not_found", "Partner not found");
        return specialists.specialistsOf(partnerId);
    }

    @Transactional
    public SpecialistView linkSpecialist(UUID partnerId, UUID id, LinkSpecialist req) {
        String subject = req.memberSubject().strip();
        try {
            var linked = specialists.linkSpecialist(partnerId, id, subject);
            if (linked.isPresent()) return linked.get();
            var existing = specialists.specialistLinkedTo(partnerId, id, subject);
            if (existing.isPresent()) return existing.get();
        } catch (DuplicateKeyException e) {
            throw new ApiException(HttpStatus.CONFLICT, "already_linked", "The subject already belongs to a specialist");
        }
        specialists.specialistOf(partnerId, id).orElseThrow(() ->
                new ApiException(HttpStatus.NOT_FOUND, "specialist_not_found", "Specialist not found"));
        throw new ApiException(HttpStatus.CONFLICT, "specialist_already_linked", "The specialist already has an account");
    }

    public ControlOrderPage orderHistory(UUID partnerId, UUID specialistId, String status, String q, int offset, int limit) {
        if ((partnerId == null) == (specialistId == null) || offset < 0 || limit < 1 || limit > 100
                || q.length() > 128 || q.indexOf(0) >= 0 || (status != null && !BookingService.STATUSES.contains(status))) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_history_filter", "Invalid order history filter");
        }
        var rows = queries.orderHistory(status, specialistId, partnerId, q.strip(), offset, limit + 1);
        return new ControlOrderPage(rows.stream().limit(limit).toList(), rows.size() > limit);
    }

    public List<ControlOrderView> controlOrders(String status, UUID specialistId) {
        if (status != null && !BookingService.STATUSES.contains(status)) throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_status", "Unknown status");
        return queries.controlOrders(status, specialistId, 200);
    }

    public List<CategoryView> controlCategories() { return repo.categories(false); }

    @Transactional
    public CategoryView createCategory(CategoryInput in) {
        UUID id = repo.createCategory(in);
        return repo.categories(false).stream().filter(c -> c.id().equals(id)).findFirst().orElseThrow();
    }

    @Transactional
    public CategoryView updateCategory(UUID id, CategoryInput in) {
        if (!repo.updateCategory(id, in)) throw new ApiException(HttpStatus.NOT_FOUND, "category_not_found", "Category not found");
        return repo.categories(false).stream().filter(c -> c.id().equals(id)).findFirst().orElseThrow();
    }

    public List<ControlServiceView> controlServices() { return queries.controlServices(); }

    @Transactional
    public List<ControlServiceView> setServiceActive(UUID id, boolean active) {
        if (!repo.setOfferActive(id, active)) throw new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found");
        return queries.controlServices();
    }

    @Transactional(readOnly = true, isolation = org.springframework.transaction.annotation.Isolation.REPEATABLE_READ)
    public PerformanceReport performance(UUID specialistId, UUID partnerId) {
        if ((specialistId == null) == (partnerId == null)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_performance_scope", "Specify one specialist or partner");
        }
        if (specialistId != null ? !specialists.specialistExists(specialistId) : !repo.partnerExists(partnerId)) {
            throw new ApiException(HttpStatus.NOT_FOUND, "performance_subject_not_found", "Specialist or partner not found");
        }
        return queries.performance(specialistId, partnerId, clock.instant());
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

    public List<ControlSpecialistView> controlSpecialists() { return specialists.controlSpecialists(); }

    /** Read-only weekly schedule of one specialist for Control (slot 035); empty = no personal restriction. */
    public Schedule controlSpecialistSchedule(UUID specialistId) {
        if (!specialists.specialistExists(specialistId)) {
            throw new ApiException(HttpStatus.NOT_FOUND, "specialist_not_found", "Specialist not found");
        }
        return new Schedule(schedules.specialistSchedule(specialistId));
    }

    public List<AuditEntry> audit(UUID bookingId) {
        if (!repo.bookingExists(bookingId)) throw new ApiException(HttpStatus.NOT_FOUND, "booking_not_found", "Booking request not found");
        return queries.audit(bookingId);
    }
}
