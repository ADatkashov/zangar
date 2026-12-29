package com.zangar.beauty.appointment.application;

import com.zangar.beauty.appointment.domain.AppointmentItem;
import com.zangar.beauty.appointment.domain.AppointmentLifecycle;
import com.zangar.beauty.appointment.domain.AppointmentView;
import com.zangar.beauty.appointment.domain.SlotQuery;
import com.zangar.beauty.appointment.domain.SlotView;
import com.zangar.beauty.appointment.domain.VisitTiming;
import com.zangar.beauty.appointment.infrastructure.AppointmentReadRepository;
import com.zangar.beauty.appointment.infrastructure.AppointmentScope;
import com.zangar.beauty.catalog.domain.Languages;
import java.time.Clock;
import java.time.Duration;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Times an existing visit can move to. It is sized by the visit's own snapshot and does not count the visit
 * against itself, so the catalog slot read must not be used for rescheduling.
 */
@Service
public class RescheduleSlotsService {
    private final AppointmentReadRepository reads;
    private final SlotsService slots;
    private final BookingSettings settings;
    private final Clock clock;

    RescheduleSlotsService(AppointmentReadRepository reads, SlotsService slots, BookingSettings settings, Clock clock) {
        this.reads = reads;
        this.slots = slots;
        this.settings = settings;
        this.clock = clock;
    }

    @Transactional(readOnly = true)
    public List<SlotView> consumerSlots(String consumer, UUID id, LocalDate date) {
        AppointmentView visit = reads.requiredScoped(AppointmentScope.consumer(consumer, id), Languages.DEFAULT, true);
        AppointmentLifecycle.requireReschedulable(visit.status());
        VisitTiming.requireConsumerMayChange(visit.status(), visit.slotStart().toInstant(), clock.instant(),
                settings.cancelWindow());
        return slots(visit, visit.specialistId(), date, settings.minLead());
    }

    /** The salon may look at another master's times before moving the visit to them. */
    @Transactional(readOnly = true)
    public List<SlotView> partnerSlots(UUID partnerId, UUID id, LocalDate date, UUID specialistId) {
        AppointmentView visit = reads.requiredScoped(AppointmentScope.partner(partnerId, id), Languages.DEFAULT, false);
        AppointmentLifecycle.requireReschedulable(visit.status());
        if (specialistId != null) slots.requireSpecialist(partnerId, specialistId);
        return slots(visit, specialistId != null ? specialistId : visit.specialistId(), date, Duration.ZERO);
    }

    private List<SlotView> slots(AppointmentView visit, UUID specialistId, LocalDate date, Duration lead) {
        var zone = slots.rescheduleZone(visit.partnerId(), visit.items().stream().map(AppointmentItem::serviceId).toList());
        return slots.day(new SlotQuery(visit.partnerId(), zone, visit.durationMinutes() + visit.bufferMinutes(),
                specialistId, visit.id()), date, lead);
    }
}
