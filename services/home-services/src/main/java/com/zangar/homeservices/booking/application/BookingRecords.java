package com.zangar.homeservices.booking.application;

import com.zangar.homeservices.booking.application.Dtos.*;
import com.zangar.homeservices.booking.domain.BookingScope;
import com.zangar.homeservices.booking.domain.Offer;
import com.zangar.homeservices.booking.infrastructure.BookingEventRepository;
import com.zangar.homeservices.booking.infrastructure.BookingRepository;
import java.time.Instant;
import java.util.Collection;
import java.util.Optional;
import java.util.UUID;
import org.springframework.stereotype.Component;

/**
 * The booking record as other modules may use it: reads, the row lock, guarded changes and the audit trail. Every write joins the
 * caller's transaction; the caller has already decided that the action is allowed.
 */
@Component
public class BookingRecords {
    private final BookingRepository repo;
    private final BookingEventRepository events;

    BookingRecords(BookingRepository repo, BookingEventRepository events) {
        this.repo = repo;
        this.events = events;
    }

    public Optional<BookingView> consumerBooking(String consumer, UUID id) { return repo.consumerBooking(consumer, id); }

    public Optional<PartnerBookingView> partnerBooking(UUID partnerId, UUID id) { return repo.partnerBooking(partnerId, id); }

    public Optional<ProJobView> proJob(UUID specialistId, UUID id) { return repo.proJob(specialistId, id); }

    public boolean exists(UUID id) { return repo.bookingExists(id); }

    public Optional<UUID> offerIdOf(UUID id) { return repo.offerIdOf(id); }

    public Optional<String> statusOf(BookingScope scope, UUID id) { return repo.statusOf(scope, id); }

    public void lock(UUID id) { repo.lockBooking(id); }

    public boolean transition(BookingScope scope, UUID id, Collection<String> from, String to, UUID specialist) {
        return repo.transition(scope, id, from, to, specialist);
    }

    public Optional<Offer> offerForReschedule(UUID id) { return repo.offerForReschedule(id); }

    public boolean reschedule(BookingScope scope, UUID id, Collection<String> from, String to, Instant slot) {
        return repo.reschedule(scope, id, from, to, slot);
    }

    public void setCancelReasonCategory(UUID id, String category) { repo.setCancelReasonCategory(id, category); }

    public void addEvent(UUID booking, String role, String subject, String action, String from, String to, String detail) {
        events.addEvent(booking, role, subject, action, from, to, detail);
    }
}
