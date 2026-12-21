package com.zangar.homeservices.booking;

import com.zangar.homeservices.booking.Dtos.*;
import com.zangar.homeservices.web.ApiException;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
class BookingCallService {
    private final BookingRepository repo;
    private final BookingAccess access;
    private final SpecialistRepository specialists;
    private final BookingCallRepository sessions;
    private final CallProvider calls;
    private final Clock clock;

    BookingCallService(BookingRepository repo, BookingAccess access, SpecialistRepository specialists,
                       BookingCallRepository sessions, CallProvider calls, Clock clock) {
        this.repo = repo;
        this.access = access;
        this.specialists = specialists;
        this.sessions = sessions;
        this.calls = calls;
        this.clock = clock;
    }

    /** B2: connects this partner with the booking's customer via the call provider; no phone number crosses this API. A valid session is reused. */
    @Transactional
    public CallSessionView requestCall(String subject, UUID id) {
        var m = repo.membershipOf(subject).orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN, "not_a_partner", "No partner account is linked"));
        boolean all = com.zangar.homeservices.security.PartnerAccess.callsAnyBooking(m);
        PartnerBookingView view = repo.partnerBooking(m.partnerId(), id).orElseThrow(BookingAccess::notFound);
        if (!all && !repo.memberSpecialist(subject).map(sp -> sp.equals(view.specialistId())).orElse(false)) throw BookingAccess.notFound();
        return openCallSession(m.partnerId(), id, subject, view.customerName());
    }

    /** B2 from the specialist side: same mediated session, scoped to the specialist's own job. */
    @Transactional
    public CallSessionView requestProCall(String subject, UUID id) {
        UUID specialistId = access.specialist(subject);
        ProJobView view = repo.proJob(specialistId, id).orElseThrow(BookingAccess::notFound);
        UUID partner = specialists.partnerOfSpecialist(specialistId);
        return openCallSession(partner, id, subject, view.customerName());
    }

    private CallSessionView openCallSession(UUID partner, UUID id, String initiatedBy, String customerName) {
        Instant now = clock.instant();
        var active = sessions.activeCallSession(partner, id, now);
        if (active.isPresent()) {
            var s = active.get();
            return new CallSessionView(s.id(), s.bookingId(), customerName, s.status(), s.provider(),
                    BookingTime.iso(s.expiresAt()));
        }
        Instant expires = now.plus(Duration.ofMinutes(10));
        UUID sessionId = sessions.insertCallSession(id, partner, initiatedBy, calls.mode(), expires);
        return new CallSessionView(sessionId, id, customerName, "requested", calls.mode(),
                BookingTime.iso(expires.atOffset(java.time.ZoneOffset.UTC)));
    }
}
