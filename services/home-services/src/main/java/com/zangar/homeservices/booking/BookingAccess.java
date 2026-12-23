package com.zangar.homeservices.booking;

import com.zangar.homeservices.booking.Dtos.*;
import com.zangar.homeservices.web.ApiException;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;

@Component
class BookingAccess {
    private final BookingRepository repo;
    private final SpecialistRepository specialists;

    BookingAccess(BookingRepository repo, SpecialistRepository specialists) {
        this.repo = repo;
        this.specialists = specialists;
    }

    BookingView consumerBooking(String consumer, UUID id) {
        return repo.consumerBooking(consumer, id).orElseThrow(BookingAccess::notFound);
    }

    static ApiException notFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "booking_not_found", "Booking request not found");
    }

    // ---- partner (tenant = partner of the caller) ----------------------------------------------------------------

    /** The caller's partner when their member role holds {@code permission} (ADR 015); 403 {@code insufficient_role} otherwise. */
    UUID partner(String subject, com.zangar.homeservices.security.Permission permission) {
        var m = repo.requireMembership(subject);
        if (!com.zangar.homeservices.security.PartnerAccess.allows(m.role(), permission)) {
            throw new ApiException(HttpStatus.FORBIDDEN, "insufficient_role", "Your role does not allow this");
        }
        return m.partnerId();
    }

    /** A booking the caller may read: the whole company's for BOOKINGS_READ_ALL roles, only the linked specialist's for STAFF. */
    PartnerBookingView readableBooking(String subject, UUID id) {
        var m = repo.requireMembership(subject);
        if (!com.zangar.homeservices.security.PartnerAccess.allows(m.role(), com.zangar.homeservices.security.Permission.BOOKINGS_READ)) {
            throw new ApiException(HttpStatus.FORBIDDEN, "insufficient_role", "Your role does not allow this");
        }
        var b = repo.partnerBooking(m.partnerId(), id).orElseThrow(BookingAccess::notFound);
        if (!com.zangar.homeservices.security.PartnerAccess.allows(m.role(), com.zangar.homeservices.security.Permission.BOOKINGS_READ_ALL)
                && !repo.memberSpecialist(subject).map(sp -> sp.equals(b.specialistId())).orElse(false)) {
            throw notFound();
        }
        return b;
    }

    /** A booking the caller may change on the job site: OWNER and MANAGER any of the company's, STAFF only their own assigned one; VIEWER 403. */
    PartnerBookingView writableBooking(String subject, UUID id) {
        var m = repo.requireMembership(subject);
        boolean any = com.zangar.homeservices.security.PartnerAccess.callsAnyBooking(m);
        var b = repo.partnerBooking(m.partnerId(), id).orElseThrow(BookingAccess::notFound);
        if (!any && !repo.memberSpecialist(subject).map(sp -> sp.equals(b.specialistId())).orElse(false)) {
            throw notFound();
        }
        return b;
    }

    /** Which bookings the caller's disputes view covers: {@code null} = the whole company, otherwise only that specialist's (STAFF; unlinked STAFF sees none). */
    UUID readScope(String subject) {
        var m = repo.requireMembership(subject);
        if (com.zangar.homeservices.security.PartnerAccess.allows(m.role(), com.zangar.homeservices.security.Permission.BOOKINGS_READ_ALL)) {
            return null;
        }
        return repo.memberSpecialist(subject).orElse(new UUID(0, 0));
    }

    UUID partner(String subject) {
        return repo.partnerOf(subject).orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN, "not_a_partner", "No partner account is linked"));
    }

    UUID specialist(String subject) {
        SpecialistView linked = specialists.specialistViewOfSubject(subject)
                .orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN, "not_a_specialist", "No specialist account is linked"));
        if (!linked.active()) {
            throw new ApiException(HttpStatus.FORBIDDEN, "specialist_deactivated", "The specialist account was deactivated by the company");
        }
        if (linked.restricted()) {
            throw new ApiException(HttpStatus.FORBIDDEN, "account_restricted", "The specialist account is temporarily restricted");
        }
        return linked.id();
    }
}
