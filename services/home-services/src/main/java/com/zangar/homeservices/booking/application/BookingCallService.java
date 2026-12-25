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
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class BookingCallService {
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
        return openCallSession(partners.linkedPartner(subject), id, subject, view.customerName());
    }

    /** B2 from the specialist side: same mediated session, scoped to the specialist's own job. */
    @Transactional
    public CallSessionView requestProCall(String subject, UUID id) {
        UUID specialistId = specialistAccess.specialist(subject);
        ProJobView view = repo.proJob(specialistId, id).orElseThrow(BookingAccess::notFound);
        UUID partner = specialists.partnerOf(specialistId);
        return openCallSession(partner, id, subject, view.customerName());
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
