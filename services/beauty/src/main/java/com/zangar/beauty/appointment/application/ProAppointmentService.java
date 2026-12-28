package com.zangar.beauty.appointment.application;

import com.zangar.beauty.appointment.domain.AppointmentTransition;
import com.zangar.beauty.appointment.domain.AppointmentView;
import com.zangar.beauty.appointment.infrastructure.AppointmentReadRepository;
import com.zangar.beauty.appointment.infrastructure.AppointmentScope;
import com.zangar.beauty.catalog.domain.Languages;
import java.util.List;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Specialist use cases over the appointments assigned to them. */
@Service
public class ProAppointmentService {
    private final AppointmentReadRepository reads;
    private final AppointmentTransitions transitions;

    ProAppointmentService(AppointmentReadRepository reads, AppointmentTransitions transitions) {
        this.reads = reads;
        this.transitions = transitions;
    }

    @Transactional(readOnly = true)
    public List<AppointmentView> appointments(UUID specialistId) {
        return reads.proAppointments(specialistId);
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
        return transitions.apply(scope, current, AppointmentTransition.PRO_START, subject, expectedVersion);
    }

    @Transactional
    public AppointmentView complete(UUID specialistId, String subject, UUID id, Integer expectedVersion) {
        AppointmentScope scope = AppointmentScope.pro(specialistId, id);
        AppointmentView current = reads.requiredScoped(scope, Languages.DEFAULT, false);
        return transitions.apply(scope, current, AppointmentTransition.PRO_COMPLETE, subject, expectedVersion);
    }
}
