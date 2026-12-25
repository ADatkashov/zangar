package com.zangar.homeservices.booking.application;

import com.zangar.homeservices.booking.application.Dtos.*;
import com.zangar.homeservices.booking.infrastructure.BookingRepository;
import com.zangar.homeservices.specialists.application.SpecialistDtos.*;
import com.zangar.homeservices.specialists.infrastructure.SpecialistRepository;
import com.zangar.homeservices.web.ApiException;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;

@Component
public class BookingAccess {
    private final BookingRepository repo;
    private final SpecialistRepository specialists;

    public BookingAccess(BookingRepository repo, SpecialistRepository specialists) {
        this.repo = repo;
        this.specialists = specialists;
    }

    public BookingView consumerBooking(String consumer, UUID id) {
        return repo.consumerBooking(consumer, id).orElseThrow(BookingAccess::notFound);
    }

    public static ApiException notFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "booking_not_found", "Booking request not found");
    }

    // ---- partner (tenant = partner of the caller) ----------------------------------------------------------------

    /** The caller's partner when their member role holds {@code permission} (ADR 015); 403 {@code insufficient_role} otherwise. */
    public UUID partner(String subject, com.zangar.homeservices.partners.domain.Permission permission) {
        var m = repo.requireMembership(subject);
        if (!com.zangar.homeservices.partners.application.PartnerAccess.allows(m.role(), permission)) {
            throw new ApiException(HttpStatus.FORBIDDEN, "insufficient_role", "Your role does not allow this");
        }
        return m.partnerId();
    }

    /** A booking the caller may read: the whole company's for BOOKINGS_READ_ALL roles, only the linked specialist's for STAFF. */
    public PartnerBookingView readableBooking(String subject, UUID id) {
        var m = repo.requireMembership(subject);
        if (!com.zangar.homeservices.partners.application.PartnerAccess.allows(m.role(), com.zangar.homeservices.partners.domain.Permission.BOOKINGS_READ)) {
            throw new ApiException(HttpStatus.FORBIDDEN, "insufficient_role", "Your role does not allow this");
        }
        var b = repo.partnerBooking(m.partnerId(), id).orElseThrow(BookingAccess::notFound);
        if (!com.zangar.homeservices.partners.application.PartnerAccess.allows(m.role(), com.zangar.homeservices.partners.domain.Permission.BOOKINGS_READ_ALL)
                && !repo.memberSpecialist(subject).map(sp -> sp.equals(b.specialistId())).orElse(false)) {
            throw notFound();
        }
        return b;
    }

    /** A booking the caller may change on the job site: OWNER and MANAGER any of the company's, STAFF only their own assigned one; VIEWER 403. */
    public PartnerBookingView writableBooking(String subject, UUID id) {
        var m = repo.requireMembership(subject);
        boolean any = com.zangar.homeservices.partners.application.PartnerAccess.callsAnyBooking(m);
        var b = repo.partnerBooking(m.partnerId(), id).orElseThrow(BookingAccess::notFound);
        if (!any && !repo.memberSpecialist(subject).map(sp -> sp.equals(b.specialistId())).orElse(false)) {
            throw notFound();
        }
        return b;
    }

    /** Which bookings the caller's disputes view covers: {@code null} = the whole company, otherwise only that specialist's (STAFF; unlinked STAFF sees none). */
    public UUID readScope(String subject) {
        var m = repo.requireMembership(subject);
        if (com.zangar.homeservices.partners.application.PartnerAccess.allows(m.role(), com.zangar.homeservices.partners.domain.Permission.BOOKINGS_READ_ALL)) {
            return null;
        }
        return repo.memberSpecialist(subject).orElse(new UUID(0, 0));
    }

    public UUID partner(String subject) {
        return repo.partnerOf(subject).orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN, "not_a_partner", "No partner account is linked"));
    }

    public UUID specialist(String subject) {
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
