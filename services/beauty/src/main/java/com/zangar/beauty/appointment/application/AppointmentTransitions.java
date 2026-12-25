package com.zangar.beauty.appointment.application;

import com.zangar.beauty.appointment.domain.AppointmentLifecycle;
import com.zangar.beauty.appointment.domain.AppointmentTransition;
import com.zangar.beauty.appointment.domain.AppointmentView;
import com.zangar.beauty.appointment.domain.ServiceContext;
import com.zangar.beauty.appointment.infrastructure.AppointmentReadRepository;
import com.zangar.beauty.appointment.infrastructure.AppointmentScope;
import com.zangar.beauty.appointment.infrastructure.AppointmentWriteRepository;
import com.zangar.beauty.catalog.domain.Languages;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.UUID;
import org.springframework.stereotype.Component;

/**
 * The shared transition machinery of all roles. It opens no transaction of its own:
 * callers run it inside their use-case transaction, so the check and the guarded update stay atomic.
 */
@Component
class AppointmentTransitions {
    private final AppointmentReadRepository reads;
    private final AppointmentWriteRepository writes;
    private final SlotsService slots;

    AppointmentTransitions(AppointmentReadRepository reads, AppointmentWriteRepository writes, SlotsService slots) {
        this.reads = reads;
        this.writes = writes;
        this.slots = slots;
    }

    AppointmentView reschedule(
            AppointmentScope scope, AppointmentView current, String actorRole, String actorSubject,
            Instant newSlot, UUID finalSpecialist, String language, boolean includeReason) {
        AppointmentLifecycle.requireReschedulable(current.status());
        ServiceContext service = slots.loadBookableService(current.serviceId());
        OffsetDateTime requested = newSlot.atOffset(ZoneOffset.UTC);
        slots.validateSlot(service, finalSpecialist, requested, current.id());
        String to = AppointmentLifecycle.statusAfterReschedule(current.status());
        OffsetDateTime slotEnd = requested.plusMinutes(current.durationMinutes() + current.bufferMinutes());
        if (writes.reschedule(scope, requested, slotEnd, finalSpecialist, current.status(), to) == 0) {
            throw AppointmentLifecycle.invalidState();
        }
        writes.addEvent(current.id(), actorRole, actorSubject, "reschedule", current.status(), to, requested.toString());
        return reads.requiredScoped(scope, language, includeReason);
    }

    /** A plain business or specialist action: no specialist change, no consumer reason. */
    AppointmentView apply(AppointmentScope scope, AppointmentView current, AppointmentTransition transition, String actorSubject) {
        return apply(scope, current, transition, transition.to(), actorSubject, null, null, false, Languages.DEFAULT, false);
    }

    AppointmentView apply(
            AppointmentScope scope, AppointmentView current, AppointmentTransition transition, String to,
            String actorSubject, UUID specialistId, String consumerReason, boolean setConsumerReason,
            String language, boolean includeReason) {
        if (!transition.allows(current.status())) throw AppointmentLifecycle.invalidState();
        String actorRole = transition.actorRole();
        if (writes.changeStatus(scope, transition.from(), to, specialistId, transition.clearsSpecialist(),
                consumerReason, setConsumerReason, actorRole) == 0) {
            throw AppointmentLifecycle.invalidState();
        }
        writes.addEvent(current.id(), actorRole, actorSubject, transition.action(), current.status(), to,
                setConsumerReason ? consumerReason : null);
        return reads.requiredScoped(scope, language, includeReason);
    }
}
