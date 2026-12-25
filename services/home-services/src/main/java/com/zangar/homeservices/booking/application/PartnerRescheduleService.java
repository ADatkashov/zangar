package com.zangar.homeservices.booking.application;

import com.zangar.homeservices.booking.application.Dtos.PartnerBookingView;
import com.zangar.homeservices.booking.infrastructure.BookingRepository;
import com.zangar.homeservices.partners.domain.Permission;
import java.time.OffsetDateTime;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Partner reschedule with a recorded reason; the slot move itself is the shared one in {@link BookingService}. */
@Service
public class PartnerRescheduleService {
    private final BookingAccess access;
    private final BookingRepository repo;
    private final BookingService bookings;

    public PartnerRescheduleService(BookingAccess access, BookingRepository repo, BookingService bookings) {
        this.access = access;
        this.repo = repo;
        this.bookings = bookings;
    }

    @Transactional
    public PartnerBookingView reschedule(String subject, UUID id, OffsetDateTime slot, String reason) {
        UUID partner = access.partner(subject, Permission.BOOKINGS_WRITE);
        var current = repo.partnerBooking(partner, id).orElseThrow(BookingAccess::notFound);
        // idempotent replay: the booking already sits on the requested slot, so no second move or audit event
        if (OffsetDateTime.parse(current.slot()).toInstant().equals(slot.toInstant())) return current;
        bookings.rescheduleTo(BookingRepository.Scope.ofPartner(partner), id, "business", subject, slot, reason);
        return repo.partnerBooking(partner, id).orElseThrow();
    }
}
