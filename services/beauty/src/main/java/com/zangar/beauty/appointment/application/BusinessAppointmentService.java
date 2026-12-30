package com.zangar.beauty.appointment.application;

import com.zangar.beauty.appointment.domain.VisitTiming;
import java.time.Duration;
import com.zangar.beauty.appointment.domain.ListWindow;
import com.zangar.beauty.appointment.domain.ListSlice;
import com.zangar.beauty.appointment.domain.AppointmentLifecycle;
import com.zangar.beauty.appointment.domain.AppointmentTransition;
import com.zangar.beauty.appointment.domain.AppointmentView;
import com.zangar.beauty.appointment.infrastructure.AppointmentReadRepository;
import com.zangar.beauty.appointment.infrastructure.AppointmentScope;
import com.zangar.beauty.catalog.domain.Languages;
import java.time.Clock;
import java.time.OffsetDateTime;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Salon use cases over the appointments of one partner. */
@Service
public class BusinessAppointmentService {
    private final AppointmentReadRepository reads;
    private final AppointmentTransitions transitions;
    private final SlotsService slots;
    private final Clock clock;
    private final BookingSettings settings;

    BusinessAppointmentService(AppointmentReadRepository reads, AppointmentTransitions transitions, SlotsService slots, Clock clock,
                               BookingSettings settings) {
        this.settings = settings;
        this.reads = reads;
        this.transitions = transitions;
        this.slots = slots;
        this.clock = clock;
    }

    @Transactional(readOnly = true)
    public ListSlice<AppointmentView> appointments(UUID partnerId, String status, ListWindow window) {
        return reads.partnerAppointments(partnerId, AppointmentLifecycle.checkedStatus(status), window);
    }

    @Transactional(readOnly = true)
    public AppointmentView appointment(UUID partnerId, UUID id) {
        return reads.requiredScoped(AppointmentScope.partner(partnerId, id), Languages.DEFAULT, false);
    }

    @Transactional
    public AppointmentView confirm(UUID partnerId, String subject, UUID id, UUID specialistId, Integer expectedVersion) {
        slots.lockSalon(partnerId);
        AppointmentScope scope = AppointmentScope.partner(partnerId, id);
        AppointmentView current = reads.requiredScoped(scope, Languages.DEFAULT, false);
        AppointmentLifecycle.requireVersion(current.version(), expectedVersion);
        if (!AppointmentTransition.BUSINESS_CONFIRM.allows(current.status())) throw AppointmentLifecycle.invalidState();
        UUID finalSpecialist = specialistId != null ? specialistId : current.specialistId();
        String to = AppointmentTransition.BUSINESS_CONFIRM.to();
        if (finalSpecialist != null) {
            requireSpecialistFree(partnerId, finalSpecialist, current);
            to = AppointmentTransition.BUSINESS_ASSIGN.to();
        }
        return transitions.apply(scope, current, AppointmentTransition.BUSINESS_CONFIRM, to, subject,
                finalSpecialist, null, false, Languages.DEFAULT, false, expectedVersion);
    }

    @Transactional
    public AppointmentView assign(UUID partnerId, String subject, UUID id, UUID specialistId, Integer expectedVersion) {
        slots.lockSalon(partnerId);
        AppointmentScope scope = AppointmentScope.partner(partnerId, id);
        AppointmentView current = reads.requiredScoped(scope, Languages.DEFAULT, false);
        AppointmentLifecycle.requireVersion(current.version(), expectedVersion);
        if (!AppointmentTransition.BUSINESS_ASSIGN.allows(current.status())) throw AppointmentLifecycle.invalidState();
        requireSpecialistFree(partnerId, specialistId, current);
        return transitions.apply(scope, current, AppointmentTransition.BUSINESS_ASSIGN, AppointmentTransition.BUSINESS_ASSIGN.to(),
                subject, specialistId, null, false, Languages.DEFAULT, false, expectedVersion);
    }

    @Transactional
    public AppointmentView decline(UUID partnerId, String subject, UUID id, Integer expectedVersion) {
        AppointmentScope scope = AppointmentScope.partner(partnerId, id);
        AppointmentView current = reads.requiredScoped(scope, Languages.DEFAULT, false);
        return transitions.apply(scope, current, AppointmentTransition.BUSINESS_DECLINE, subject, expectedVersion);
    }

    @Transactional
    public AppointmentView cancel(UUID partnerId, String subject, UUID id, Integer expectedVersion) {
        AppointmentScope scope = AppointmentScope.partner(partnerId, id);
        AppointmentView current = reads.requiredScoped(scope, Languages.DEFAULT, false);
        return transitions.apply(scope, current, AppointmentTransition.BUSINESS_CANCEL, subject, expectedVersion);
    }

    @Transactional
    public AppointmentView start(UUID partnerId, String subject, UUID id, Integer expectedVersion) {
        AppointmentScope scope = AppointmentScope.partner(partnerId, id);
        AppointmentView current = reads.requiredScoped(scope, Languages.DEFAULT, false);
        requireDue(current, AppointmentTransition.BUSINESS_START);
        return transitions.apply(scope, current, AppointmentTransition.BUSINESS_START, subject, expectedVersion);
    }

    @Transactional
    public AppointmentView complete(UUID partnerId, String subject, UUID id, Integer expectedVersion) {
        AppointmentScope scope = AppointmentScope.partner(partnerId, id);
        AppointmentView current = reads.requiredScoped(scope, Languages.DEFAULT, false);
        requireDue(current, AppointmentTransition.BUSINESS_COMPLETE);
        return transitions.apply(scope, current, AppointmentTransition.BUSINESS_COMPLETE, subject, expectedVersion);
    }

    @Transactional
    public AppointmentView noShow(UUID partnerId, String subject, UUID id, Integer expectedVersion) {
        AppointmentScope scope = AppointmentScope.partner(partnerId, id);
        AppointmentView current = reads.requiredScoped(scope, Languages.DEFAULT, false);
        AppointmentLifecycle.requireVersion(current.version(), expectedVersion);
        AppointmentLifecycle.requireNoShowAllowed(current.status(), current.slotStart().toInstant(), clock.instant());
        return transitions.apply(scope, current, AppointmentTransition.BUSINESS_NO_SHOW, subject, expectedVersion);
    }

    @Transactional
    public AppointmentView reschedule(UUID partnerId, String subject, UUID id, OffsetDateTime newSlot, UUID specialistId, Integer expectedVersion) {
        AppointmentScope scope = AppointmentScope.partner(partnerId, id);
        AppointmentView current = reads.requiredScoped(scope, Languages.DEFAULT, false);
        return transitions.reschedule(scope, current, "business", subject, newSlot.toInstant(), specialistId, Languages.DEFAULT,
                false, expectedVersion, Duration.ZERO);
    }

    /** Only a visit in the right status is judged by time, so a finished one still answers invalid_state. */
    private void requireDue(AppointmentView current, AppointmentTransition transition) {
        if (transition.allows(current.status())) {
            VisitTiming.requireDue(current.slotStart().toInstant(), clock.instant(), settings.startEarlyWindow());
        }
    }

    private void requireSpecialistFree(UUID partnerId, UUID specialistId, AppointmentView current) {
        slots.assertSpecialistCanTake(partnerId, specialistId, current.slotStart().toInstant(),
                current.durationMinutes() + current.bufferMinutes(), current.id());
    }
}
