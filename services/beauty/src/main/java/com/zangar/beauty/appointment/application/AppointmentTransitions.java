package com.zangar.beauty.appointment.application;

import com.zangar.beauty.appointment.infrastructure.ConsumerCalendar;
import com.zangar.beauty.appointment.domain.SlotQuery;
import java.time.Duration;
import com.zangar.beauty.appointment.domain.AppointmentItem;
import com.zangar.beauty.appointment.domain.AppointmentLifecycle;
import com.zangar.beauty.appointment.domain.AppointmentTransition;
import com.zangar.beauty.appointment.domain.AppointmentView;
import com.zangar.beauty.appointment.infrastructure.AppointmentReadRepository;
import com.zangar.beauty.appointment.infrastructure.AppointmentScope;
import com.zangar.beauty.appointment.infrastructure.AppointmentWriteRepository;
import com.zangar.beauty.catalog.domain.Languages;
import com.zangar.beauty.promo.application.PromoService;
import com.zangar.beauty.web.ApiException;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.util.Set;
import java.util.UUID;
import org.springframework.stereotype.Component;

/**
 * The shared transition machinery of all roles. It opens no transaction of its own:
 * callers run it inside their use-case transaction, so the check and the guarded update stay atomic.
 */
@Component
class AppointmentTransitions {
    private static final Set<String> NO_VISIT = Set.of("cancelled", "declined", "no_show");

    private final PromoService promos;
    private final ConsumerCalendar calendar;
    private final AppointmentReadRepository reads;
    private final AppointmentWriteRepository writes;
    private final SlotsService slots;

    AppointmentTransitions(AppointmentReadRepository reads, AppointmentWriteRepository writes, SlotsService slots,
                           ConsumerCalendar calendar, PromoService promos) {
        this.promos = promos;
        this.calendar = calendar;
        this.reads = reads;
        this.writes = writes;
        this.slots = slots;
    }

    AppointmentView reschedule(
            AppointmentScope scope, AppointmentView current, String actorRole, String actorSubject,
            Instant newSlot, UUID requestedSpecialist, String language, boolean includeReason, Integer expectedVersion,
            Duration lead) {
        slots.lockSalon(current.partnerId());
        // Read again under the lock: an assignment or another reschedule may have finished meanwhile.
        AppointmentView locked = reads.requiredScoped(scope, language, includeReason);
        AppointmentLifecycle.requireVersion(locked.version(), expectedVersion);
        UUID finalSpecialist = requestedSpecialist != null ? requestedSpecialist : locked.specialistId();
        AppointmentLifecycle.requireReschedulable(locked.status());
        ZoneId zone = slots.rescheduleZone(locked.partnerId(), locked.items().stream().map(AppointmentItem::serviceId).toList());
        int occupied = locked.durationMinutes() + locked.bufferMinutes();
        slots.validateSlot(new SlotQuery(locked.partnerId(), zone, occupied, finalSpecialist, locked.id()), newSlot, lead);
        String to = AppointmentLifecycle.statusAfterReschedule(locked.status(), finalSpecialist != null);
        calendar.claimMove(locked.id(), newSlot, newSlot.plusSeconds(occupied * 60L));
        OffsetDateTime requested = newSlot.atOffset(ZoneOffset.UTC);
        if (writes.reschedule(scope, requested, requested.plusMinutes(occupied), finalSpecialist, locked.version(),
                locked.status(), to) == 0) {
            throw lost(expectedVersion);
        }
        writes.addEvent(locked.id(), actorRole, actorSubject, "reschedule", locked.status(), to, requested.toString());
        return reads.requiredScoped(scope, language, includeReason);
    }

    /** Reads under the row lock, so a check by status or time still holds when the change is applied. */
    AppointmentView lockedCurrent(AppointmentScope scope) {
        writes.lock(scope);
        return reads.requiredScoped(scope, Languages.DEFAULT, false);
    }

    /** A plain business or specialist action: no specialist change, no consumer reason. */
    AppointmentView apply(AppointmentScope scope, AppointmentView current, AppointmentTransition transition, String actorSubject,
                          Integer expectedVersion) {
        return apply(scope, current, transition, transition.to(), actorSubject, null, null, false, Languages.DEFAULT, false,
                expectedVersion);
    }

    AppointmentView apply(
            AppointmentScope scope, AppointmentView current, AppointmentTransition transition, String to,
            String actorSubject, UUID specialistId, String consumerReason, boolean setConsumerReason,
            String language, boolean includeReason, Integer expectedVersion) {
        // Read again under the row lock: the history must record the status this change really replaced.
        writes.lock(scope);
        AppointmentView locked = reads.requiredScoped(scope, language, includeReason);
        AppointmentLifecycle.requireVersion(locked.version(), expectedVersion);
        if (!transition.allows(locked.status())) throw AppointmentLifecycle.invalidState();
        String actorRole = transition.actorRole();
        if (writes.changeStatus(scope, transition.from(), to, specialistId, transition.clearsSpecialist(),
                consumerReason, setConsumerReason, actorRole, expectedVersion) == 0) {
            throw lost(expectedVersion);
        }
        writes.addEvent(locked.id(), actorRole, actorSubject, transition.action(), locked.status(), to,
                setConsumerReason ? consumerReason : null);
        // A visit that will not happen gives its promo code back.
        if (NO_VISIT.contains(to)) promos.releaseReservation(locked.id());
        if (transition.clearsSpecialist()) {
            // The specialist no longer matches their own scope: answer from the salon's, without the client's contact.
            return reads.requiredScoped(AppointmentScope.partner(locked.partnerId(), locked.id()), language, includeReason)
                    .withoutClientContact();
        }
        return reads.requiredScoped(scope, language, includeReason);
    }

    /** A guarded update matched nothing because another change won the race. */
    private static ApiException lost(Integer expectedVersion) {
        return expectedVersion == null ? AppointmentLifecycle.invalidState() : AppointmentLifecycle.staleVersion();
    }
}
