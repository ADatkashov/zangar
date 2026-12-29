package com.zangar.beauty.appointment.application;

import com.zangar.beauty.appointment.domain.AppointmentLifecycle;
import com.zangar.beauty.appointment.domain.VisitTiming;
import java.time.Clock;
import com.zangar.beauty.appointment.domain.ListWindow;
import com.zangar.beauty.appointment.domain.ListSlice;
import com.zangar.beauty.appointment.domain.AppointmentTransition;
import com.zangar.beauty.appointment.domain.AppointmentView;
import com.zangar.beauty.appointment.infrastructure.AppointmentReadRepository;
import com.zangar.beauty.appointment.infrastructure.AppointmentScope;
import com.zangar.beauty.catalog.domain.Languages;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Specialist use cases over the appointments assigned to them. */
@Service
public class ProAppointmentService {
    private final AppointmentReadRepository reads;
    private final AppointmentTransitions transitions;
    private final Clock clock;
    private final BookingSettings settings;

    ProAppointmentService(AppointmentReadRepository reads, AppointmentTransitions transitions, Clock clock,
                          BookingSettings settings) {
        this.clock = clock;
        this.settings = settings;
        this.reads = reads;
        this.transitions = transitions;
    }

    @Transactional(readOnly = true)
    public ListSlice<AppointmentView> appointments(UUID specialistId, String status, ListWindow window) {
        return reads.proAppointments(specialistId, AppointmentLifecycle.checkedStatus(status), window);
    }

    @Transactional(readOnly = true)
    public AppointmentView appointment(UUID specialistId, UUID id) {
        return reads.requiredScoped(AppointmentScope.pro(specialistId, id), Languages.DEFAULT, false);
    }

    @Transactional
    public AppointmentView accept(UUID specialistId, String subject, UUID id, Integer expectedVersion) {
        AppointmentScope scope = AppointmentScope.pro(specialistId, id);
        AppointmentView current = reads.requiredScoped(scope, Languages.DEFAULT, false);
        return transitions.apply(scope, current, AppointmentTransition.PRO_ACCEPT, subject, expectedVersion);
    }

    @Transactional
    public AppointmentView decline(UUID specialistId, String subject, UUID id, Integer expectedVersion) {
        AppointmentScope scope = AppointmentScope.pro(specialistId, id);
        AppointmentView current = reads.requiredScoped(scope, Languages.DEFAULT, false);
        return transitions.apply(scope, current, AppointmentTransition.PRO_DECLINE, subject, expectedVersion);
    }

    @Transactional
    public AppointmentView start(UUID specialistId, String subject, UUID id, Integer expectedVersion) {
        AppointmentScope scope = AppointmentScope.pro(specialistId, id);
        AppointmentView current = reads.requiredScoped(scope, Languages.DEFAULT, false);
        if (AppointmentTransition.PRO_START.allows(current.status())) {
            VisitTiming.requireDue(current.slotStart().toInstant(), clock.instant(), settings.startEarlyWindow());
        }
        return transitions.apply(scope, current, AppointmentTransition.PRO_START, subject, expectedVersion);
    }

    @Transactional
    public AppointmentView complete(UUID specialistId, String subject, UUID id, Integer expectedVersion) {
        AppointmentScope scope = AppointmentScope.pro(specialistId, id);
        AppointmentView current = reads.requiredScoped(scope, Languages.DEFAULT, false);
        if (AppointmentTransition.PRO_COMPLETE.allows(current.status())) {
            VisitTiming.requireDue(current.slotStart().toInstant(), clock.instant(), settings.startEarlyWindow());
        }
        return transitions.apply(scope, current, AppointmentTransition.PRO_COMPLETE, subject, expectedVersion);
    }
}
