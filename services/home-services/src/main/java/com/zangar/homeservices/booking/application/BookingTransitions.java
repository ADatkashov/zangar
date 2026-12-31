package com.zangar.homeservices.booking.application;

import com.zangar.homeservices.booking.domain.BookingLifecycle;
import com.zangar.homeservices.booking.domain.BookingScope;
import com.zangar.homeservices.booking.domain.Offer;
import com.zangar.homeservices.booking.domain.OrderClosed;
import com.zangar.homeservices.booking.infrastructure.BookingEventRepository;
import com.zangar.homeservices.booking.infrastructure.BookingRepository;
import com.zangar.homeservices.shared.WireTime;
import com.zangar.homeservices.web.ApiException;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.util.Set;
import java.util.UUID;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;

/** The guarded moves every role shares. Each runs in the caller's transaction. */
@Component
public class BookingTransitions {
    private final BookingRepository repo;
    private final BookingEventRepository events;
    private final BookingExpiry expiry;
    private final BookingSlotService availability;

    private final ApplicationEventPublisher published;

    BookingTransitions(BookingRepository repo, BookingEventRepository events, BookingExpiry expiry, BookingSlotService availability,
                       ApplicationEventPublisher published) {
        this.published = published;
        this.repo = repo;
        this.events = events;
        this.expiry = expiry;
        this.availability = availability;
    }

    /**
     * One guarded transition + its audit event, in the caller's transaction. Absent or out-of-scope rows are 404 (another
     * tenant's row is indistinguishable from a missing one); a row in a status outside {@code from} is 409 invalid_state.
     */
    public void move(BookingScope scope, UUID id, String role, String actor, String action, Set<String> from,
                      String to, UUID specialist, String conflictMessage) {
        move(scope, id, role, actor, action, from, to, specialist, conflictMessage, null);
    }

    public void move(BookingScope scope, UUID id, String role, String actor, String action, Set<String> from,
                      String to, UUID specialist, String conflictMessage, String detail) {
        repo.statusOf(scope, id).orElseThrow(BookingAccess::notFound); // never lock a row outside the scope
        repo.lockForTransition(id);
        String before = repo.statusOf(scope, id).orElseThrow(BookingAccess::notFound);
        if (!repo.transition(scope, id, from, to, specialist)) {
            // lost a race or wrong state: re-read to report the truth, never to retry silently
            repo.statusOf(scope, id).orElseThrow(BookingAccess::notFound);
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", conflictMessage);
        }
        events.addEvent(id, role, actor, action, before, to, detail);
        if (BookingLifecycle.CLOSED.contains(to)) published.publishEvent(new OrderClosed(id));
    }

    public void rescheduleTo(BookingScope scope, UUID id, String role, String actor, OffsetDateTime requested, String reasonCode) {
        repo.statusOf(scope, id).orElseThrow(BookingAccess::notFound);
        repo.lockForTransition(id);
        expiry.expireIfDue(id);
        String before = repo.statusOf(scope, id).orElseThrow(BookingAccess::notFound);
        // A repeated request: the order already stands at that time, so no second move, event or push.
        if (BookingLifecycle.RESCHEDULABLE.contains(before) && repo.startsAt(id, requested.toInstant())) return;
        Offer offer = repo.offerForReschedule(id)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found"));
        Instant slot = requested.toInstant();
        availability.requireAvailable(offer, slot, id);
        availability.requireLeadTime(role, slot);
        availability.requireAssignedSpecialistFree(id, slot, offer.slotMinutes());
        // An accepted/assigned job goes back to `assigned`: the specialist must confirm the new time.
        String to = before.equals("accepted") ? "assigned" : before;
        try {
            if (!repo.reschedule(scope, id, BookingLifecycle.RESCHEDULABLE, to, slot)) {
                throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "The request can no longer be rescheduled");
            }
        } catch (DuplicateKeyException e) {
            throw new ApiException(HttpStatus.CONFLICT, "slot_taken", "The slot is no longer available");
        }
        events.addEvent(id, role, actor, "reschedule", before, to, WireTime.iso(slot), reasonCode); // the new time, shown in the history
    }
}
