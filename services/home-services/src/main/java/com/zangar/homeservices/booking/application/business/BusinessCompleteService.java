package com.zangar.homeservices.booking.application.business;

import com.zangar.homeservices.booking.application.BookingAccess;
import com.zangar.homeservices.booking.application.Dtos.PartnerBookingView;
import com.zangar.homeservices.booking.domain.BookingLifecycle;
import com.zangar.homeservices.booking.domain.BookingScope;
import com.zangar.homeservices.booking.domain.OpenEstimates;
import com.zangar.homeservices.booking.infrastructure.BookingEventRepository;
import com.zangar.homeservices.booking.infrastructure.BookingRepository;
import com.zangar.homeservices.partners.application.PartnerAccess;
import com.zangar.homeservices.partners.domain.Permission;
import com.zangar.homeservices.web.ApiException;
import java.util.Set;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Completion of an order by the company (D6, ref 28): the owner or a member holding {@code BOOKINGS_COMPLETE}. The Pro
 * remains the main executor; this path uses the same state machine, the same estimate guard and the same audit trail
 * (event action {@code complete}, role {@code business}, the reason as detail), so the consumer confirmation, the
 * completed-at stamp and the finance read models follow exactly as after a Pro completion.
 */
@Service
public class BusinessCompleteService {
    static final Set<String> FROM = Set.of("in_progress");

    private final BookingRepository repo;
    private final BookingEventRepository events;
    private final PartnerAccess partners;
    private final OpenEstimates estimates;

    public BusinessCompleteService(BookingRepository repo, BookingEventRepository events, PartnerAccess partners, OpenEstimates estimates) {
        this.repo = repo;
        this.events = events;
        this.partners = partners;
        this.estimates = estimates;
    }

    @Transactional
    public PartnerBookingView complete(String subject, UUID id, String reason) {
        UUID partner = partners.require(subject, Permission.BOOKINGS_COMPLETE);
        String why = reason == null ? "" : reason.strip();
        if (why.isEmpty() || why.length() > 240) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "reason_required", "A reason of 1-240 characters is required");
        }
        var scope = BookingScope.ofPartner(partner);
        repo.lockBooking(id);
        String before = repo.statusOf(scope, id).orElseThrow(BookingAccess::notFound); // another tenant's row is a missing one
        if ("completed".equals(before) && events.completedByBusiness(id)) {
            return repo.partnerBooking(partner, id).orElseThrow(); // idempotent replay: no second event
        }
        if (!FROM.contains(before)) {
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "Only an order in progress can be completed");
        }
        if (estimates.hasOpenEstimate(id)) {
            throw new ApiException(HttpStatus.CONFLICT, "estimate_pending", "The customer has not decided on the proposed price yet");
        }
        if (estimates.awaitsEstimate(id)) {
            throw new ApiException(HttpStatus.CONFLICT, "estimate_required", "The customer has to approve an estimate before the order is completed");
        }
        if (!repo.transition(scope, id, FROM, "completed", BookingLifecycle.KEEP)) {
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "Only an order in progress can be completed");
        }
        events.addEvent(id, "business", subject, "complete", before, "completed", why);
        return repo.partnerBooking(partner, id).orElseThrow();
    }
}
