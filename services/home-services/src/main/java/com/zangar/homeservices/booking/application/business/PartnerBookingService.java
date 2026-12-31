package com.zangar.homeservices.booking.application.business;

import com.zangar.homeservices.booking.application.BookingAccess;
import com.zangar.homeservices.booking.application.BookingExpiry;
import com.zangar.homeservices.booking.application.BookingTransitions;
import com.zangar.homeservices.booking.application.Dtos.*;
import com.zangar.homeservices.booking.domain.BookingLifecycle;
import com.zangar.homeservices.booking.domain.BookingScope;
import com.zangar.homeservices.booking.infrastructure.BookingEventRepository;
import com.zangar.homeservices.booking.infrastructure.BookingRepository;
import com.zangar.homeservices.partners.application.PartnerAccess;
import com.zangar.homeservices.partners.domain.Membership;
import com.zangar.homeservices.partners.domain.Permission;
import com.zangar.homeservices.specialists.application.SpecialistDirectory;
import com.zangar.homeservices.specialists.domain.PublicName;
import com.zangar.homeservices.web.ApiException;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** A company's order book: the list and history, the decision, assignment, cancellation and reschedule. */
@Service
public class PartnerBookingService {
    private static final Set<String> ASSIGNABLE_FROM = Set.of("confirmed", "assigned", "accepted");

    private final BookingRepository repo;
    private final BookingEventRepository events;
    private final BookingAccess access;
    private final BookingExpiry expiry;
    private final BookingTransitions transitions;
    private final PartnerAccess partners;
    private final SpecialistDirectory specialists;

    PartnerBookingService(BookingRepository repo, BookingEventRepository events, BookingAccess access, BookingExpiry expiry,
                          BookingTransitions transitions, PartnerAccess partners, SpecialistDirectory specialists) {
        this.repo = repo;
        this.events = events;
        this.access = access;
        this.expiry = expiry;
        this.transitions = transitions;
        this.partners = partners;
        this.specialists = specialists;
    }

    @Transactional
    public List<PartnerBookingView> partnerBookings(String subject, String status) {
        if (status != null && !BookingLifecycle.STATUSES.contains(status)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Request validation failed");
        }
        Membership m = partners.permitted(subject, Permission.BOOKINGS_READ);
        UUID partner = m.partnerId();
        expiry.expireDue(partner, null);
        var all = repo.partnerBookings(partner, status);
        if (PartnerAccess.allows(m.role(), Permission.BOOKINGS_READ_ALL)) return all;
        // ADR 015: STAFF sees only the bookings assigned to the specialist their account is linked to (none if unlinked)
        UUID own = partners.memberSpecialist(subject).orElse(null);
        return own == null ? List.of() : all.stream().filter(b -> own.equals(b.specialistId())).toList();
    }

    /** Partner-scoped history of one booking; another tenant's booking is indistinguishable from a missing one. */
    @Transactional
    public List<PartnerEventView> partnerTimeline(String subject, UUID id) {
        access.readableBooking(subject, id);
        expiry.expireIfDue(id);
        return events.partnerTimeline(id);
    }

    @Transactional(noRollbackFor = DecisionWindowClosed.class) // the automatic decline must survive the refusal
    public PartnerBookingView decide(String subject, UUID id, boolean confirm, DeclineRequest decline) {
        UUID partner = partners.require(subject, Permission.BOOKINGS_WRITE);
        repo.partnerBooking(partner, id).orElseThrow(BookingAccess::notFound);
        if (expiry.expireIfDue(id)) {
            throw new DecisionWindowClosed();
        }
        String detail = confirm || decline == null ? null : BookingLifecycle.declineDetail(decline.reason(), decline.comment());
        transitions.move(BookingScope.ofPartner(partner), id, "business", subject, confirm ? "confirm" : "decline", Set.of("pending"),
                confirm ? "confirmed" : "declined", BookingLifecycle.KEEP, "Only a pending request can be decided", detail);
        return repo.partnerBooking(partner, id).orElseThrow();
    }

    /** Assigns (or replaces) the specialist. A specialist of another partner is indistinguishable from a missing one. */
    @Transactional
    public PartnerBookingView assign(String subject, UUID id, UUID specialistId) {
        UUID partner = partners.require(subject, Permission.BOOKINGS_WRITE);
        if (!specialists.assignable(partner, specialistId)) {
            throw new ApiException(HttpStatus.NOT_FOUND, "specialist_not_found", "Specialist not found");
        }
        // Personal weekly hours gate assignment only (the slot grid stays bookable by anyone);
        // an out-of-schedule specialist is refused before any transition is attempted.
        if (repo.partnerBooking(partner, id).isPresent()) {
            repo.lockForTransition(id); // the booking first, then the specialist: every path keeps this order
            PartnerBookingView current = repo.partnerBooking(partner, id).orElseThrow(BookingAccess::notFound);
            OffsetDateTime start = OffsetDateTime.parse(current.slot());
            if (!specialists.withinSchedule(specialistId, start, current.slotMinutes())) {
                throw new ApiException(HttpStatus.CONFLICT, "specialist_not_available", "The specialist does not work at this time");
            }
            if (ASSIGNABLE_FROM.contains(current.status())
                    && !specialists.claimTime(specialistId, start.toInstant(), current.slotMinutes(), id)) {
                throw new ApiException(HttpStatus.CONFLICT, "specialist_busy", "The specialist already has a job at this time");
            }
            // asked again under the specialist's lock: a deactivation may have finished in the meantime
            if (!specialists.assignable(partner, specialistId)) {
                throw new ApiException(HttpStatus.NOT_FOUND, "specialist_not_found", "Specialist not found");
            }
        }
        try {
            transitions.move(BookingScope.ofPartner(partner), id, "business", subject, "assign", ASSIGNABLE_FROM,
                    "assigned", specialistId, "Only a confirmed or assigned request can be assigned", specialists.name(specialistId).map(PublicName::of).orElse(null));
        } catch (DuplicateKeyException e) {
            throw new ApiException(HttpStatus.CONFLICT, "specialist_busy", "The specialist already has a job at this time");
        }
        return repo.partnerBooking(partner, id).orElseThrow();
    }

    @Transactional
    public PartnerBookingView partnerCancel(String subject, UUID id, String category) {
        UUID partner = partners.require(subject, Permission.BOOKINGS_WRITE);
        var scope = BookingScope.ofPartner(partner);
        repo.statusOf(scope, id).orElseThrow(BookingAccess::notFound);
        expiry.expireIfDue(id);
        transitions.move(scope, id, "business", subject, "cancel", BookingLifecycle.BUSINESS_CANCEL, "cancelled",
                BookingLifecycle.KEEP, "The request can no longer be cancelled");
        String resolved = BookingLifecycle.cancelCategory(category, null);
        if (resolved != null) repo.setCancelReasonCategory(id, resolved);
        return repo.partnerBooking(partner, id).orElseThrow();
    }

    /** Ref 26: the company moves an order to a new slot and records why. */
    @Transactional
    public PartnerBookingView reschedule(String subject, UUID id, OffsetDateTime slot, String reason) {
        UUID partner = partners.require(subject, Permission.BOOKINGS_WRITE);
        var current = repo.partnerBooking(partner, id).orElseThrow(BookingAccess::notFound);
        // idempotent replay: the booking already sits on the requested slot, so no second move or audit event
        if (OffsetDateTime.parse(current.slot()).toInstant().equals(slot.toInstant())) return current;
        transitions.rescheduleTo(BookingScope.ofPartner(partner), id, "business", subject, slot, reason);
        return repo.partnerBooking(partner, id).orElseThrow();
    }

    private static final class DecisionWindowClosed extends ApiException {
        DecisionWindowClosed() {
            super(HttpStatus.CONFLICT, "decision_deadline_expired", "The decision window has expired");
        }
    }
}
