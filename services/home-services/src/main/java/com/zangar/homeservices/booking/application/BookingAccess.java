package com.zangar.homeservices.booking.application;

import com.zangar.homeservices.booking.application.Dtos.*;
import com.zangar.homeservices.booking.infrastructure.BookingRepository;
import com.zangar.homeservices.partners.application.PartnerAccess;
import com.zangar.homeservices.partners.domain.Membership;
import com.zangar.homeservices.partners.domain.Permission;
import com.zangar.homeservices.web.ApiException;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;

/** Which bookings a caller may see or change. */
@Component
public class BookingAccess {
    private final BookingRepository repo;
    private final PartnerAccess partners;

    BookingAccess(BookingRepository repo, PartnerAccess partners) {
        this.repo = repo;
        this.partners = partners;
    }

    public BookingView consumerBooking(String consumer, UUID id) {
        return repo.consumerBooking(consumer, id).orElseThrow(BookingAccess::notFound);
    }

    public static ApiException notFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "booking_not_found", "Booking request not found");
    }

    /** A booking the caller may read: the whole company's for BOOKINGS_READ_ALL roles, only the linked specialist's for STAFF. */
    public PartnerBookingView readableBooking(String subject, UUID id) {
        Membership m = partners.permitted(subject, Permission.BOOKINGS_READ);
        var b = repo.partnerBooking(m.partnerId(), id).orElseThrow(BookingAccess::notFound);
        if (!PartnerAccess.allows(m.role(), Permission.BOOKINGS_READ_ALL) && !assignedTo(subject, b)) {
            throw notFound();
        }
        return b;
    }

    /** A booking the caller may change on the job site: OWNER and MANAGER any of the company's, STAFF only their own assigned one; VIEWER 403. */
    public PartnerBookingView writableBooking(String subject, UUID id) {
        Membership m = partners.membership(subject);
        boolean any = PartnerAccess.callsAnyBooking(m);
        var b = repo.partnerBooking(m.partnerId(), id).orElseThrow(BookingAccess::notFound);
        if (!any && !assignedTo(subject, b)) {
            throw notFound();
        }
        return b;
    }

    private boolean assignedTo(String subject, PartnerBookingView booking) {
        return partners.memberSpecialist(subject).map(sp -> sp.equals(booking.specialistId())).orElse(false);
    }
}
