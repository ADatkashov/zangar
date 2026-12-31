package com.zangar.homeservices.booking.application;

import com.zangar.homeservices.booking.application.Dtos.*;
import com.zangar.homeservices.booking.domain.CallProvider;
import com.zangar.homeservices.booking.infrastructure.BookingCallRepository;
import com.zangar.homeservices.booking.infrastructure.BookingRepository;
import com.zangar.homeservices.partners.application.PartnerAccess;
import com.zangar.homeservices.shared.WireTime;
import com.zangar.homeservices.specialists.application.SpecialistAccess;
import com.zangar.homeservices.specialists.application.SpecialistDirectory;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.Set;
import java.util.UUID;
import com.zangar.homeservices.web.ApiException;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class BookingCallService {
    private static final Set<String> CLOSED_TO_CALLS = Set.of("completed", "declined", "cancelled");
    private final BookingAccess access;
    private final PartnerAccess partners;
    private final BookingRepository repo;
    private final SpecialistAccess specialistAccess;
    private final SpecialistDirectory specialists;
    private final BookingCallRepository sessions;
    private final CallProvider calls;
    private final Clock clock;

    BookingCallService(BookingAccess access, PartnerAccess partners, BookingRepository repo, SpecialistAccess specialistAccess, SpecialistDirectory specialists,
                       BookingCallRepository sessions, CallProvider calls, Clock clock) {
        this.access = access;
        this.partners = partners;
        this.repo = repo;
        this.specialistAccess = specialistAccess;
        this.specialists = specialists;
        this.sessions = sessions;
        this.calls = calls;
        this.clock = clock;
    }

    /** B2: connects this partner with the booking's customer via the call provider; no phone number crosses this API. A valid session is reused. */
    @Transactional
    public CallSessionView requestCall(String subject, UUID id) {
        PartnerBookingView view = access.writableBooking(subject, id);
        requireLive(view.status());
        return openCallSession(partners.linkedPartner(subject), id, subject, view.customerName());
    }

    /** B2 from the specialist side: same mediated session, scoped to the specialist's own job. */
    @Transactional
    public CallSessionView requestProCall(String subject, UUID id) {
        UUID specialistId = specialistAccess.specialist(subject);
        ProJobView view = repo.proJob(specialistId, id).orElseThrow(BookingAccess::notFound);
        requireLive(view.status());
        UUID partner = specialists.partnerOf(specialistId);
        return openCallSession(partner, id, subject, view.customerName());
    }

    /** A finished or cancelled order gives no new connection to the customer. */
    private static void requireLive(String status) {
        if (CLOSED_TO_CALLS.contains(status)) {
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "The order is closed; a call is no longer available");
        }
    }

    private CallSessionView openCallSession(UUID partner, UUID id, String initiatedBy, String customerName) {
        Instant now = clock.instant();
        var active = sessions.activeCallSession(partner, id, now);
        if (active.isPresent()) {
            var s = active.get();
            return new CallSessionView(s.id(), s.bookingId(), customerName, s.status(), s.provider(),
                    WireTime.iso(s.expiresAt()));
        }
        Instant expires = now.plus(Duration.ofMinutes(10));
        UUID sessionId = sessions.insertCallSession(id, partner, initiatedBy, calls.mode(), expires);
        return new CallSessionView(sessionId, id, customerName, "requested", calls.mode(),
                WireTime.iso(expires.atOffset(java.time.ZoneOffset.UTC)));
    }
}
