package com.zangar.beauty.appointment.application;

import com.zangar.beauty.appointment.infrastructure.ConsumerCalendar;
import com.zangar.beauty.clientcontact.domain.ClientContact;
import java.util.List;
import com.zangar.beauty.appointment.domain.CancellationPolicy;
import com.zangar.beauty.appointment.domain.SlotQuery;
import com.zangar.beauty.appointment.domain.VisitTiming;
import com.zangar.beauty.appointment.infrastructure.SlotRepository;
import java.time.Clock;
import com.zangar.beauty.appointment.domain.ListWindow;
import com.zangar.beauty.appointment.domain.ListSlice;
import com.zangar.beauty.appointment.domain.AppointmentLifecycle;
import com.zangar.beauty.appointment.domain.AppointmentTransition;
import com.zangar.beauty.appointment.domain.AppointmentView;
import com.zangar.beauty.appointment.domain.CreateAppointment;
import com.zangar.beauty.appointment.domain.Visit;
import com.zangar.beauty.appointment.infrastructure.AppointmentReadRepository;
import com.zangar.beauty.appointment.infrastructure.AppointmentScope;
import com.zangar.beauty.appointment.infrastructure.AppointmentWriteRepository;
import com.zangar.beauty.catalog.domain.Languages;
import com.zangar.beauty.web.ApiException;
import com.zangar.beauty.web.Inputs;
import com.zangar.dbrouting.domain.DomainRouting;
import java.time.OffsetDateTime;
import java.util.Objects;
import java.util.Optional;
import java.util.UUID;
import java.util.regex.Pattern;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

/** Consumer use cases: booking, own reads, cancel, reschedule and completion confirmation. */
@Service
public class ClientAppointmentService {
    private static final Pattern IDEMPOTENCY_KEY = Pattern.compile("[A-Za-z0-9_-]{8,64}");

    private final ConsumerCalendar calendar;
    private final AppointmentReadRepository reads;
    private final AppointmentWriteRepository writes;
    private final AppointmentTransitions transitions;
    private final SlotsService slots;
    private final TransactionTemplate tx;
    private final ObjectProvider<DomainRouting> routing;
    private final SlotRepository slotReads;
    private final Clock clock;
    private final BookingSettings settings;

    ClientAppointmentService(AppointmentReadRepository reads, AppointmentWriteRepository writes,
                             AppointmentTransitions transitions, SlotsService slots, PlatformTransactionManager txManager,
                             SlotRepository slotReads, Clock clock, BookingSettings settings,
                             ObjectProvider<DomainRouting> routing, ConsumerCalendar calendar) {
        this.calendar = calendar;
        this.slotReads = slotReads;
        this.clock = clock;
        this.settings = settings;
        this.reads = reads;
        this.writes = writes;
        this.transitions = transitions;
        this.slots = slots;
        this.tx = new TransactionTemplate(txManager);
        this.routing = routing;
    }

    public AppointmentView create(String consumer, String key, CreateAppointment request, ClientContact contact) {
        if (key == null || !IDEMPOTENCY_KEY.matcher(key).matches()) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "idempotency_key_required", "A valid Idempotency-Key header is required");
        }
        try {
            return tx.execute(status -> createIn(consumer, key, request, contact));
        } catch (DataIntegrityViolationException e) {
            Optional<AppointmentView> existing = reads.byIdempotency(consumer, key);
            if (existing.isPresent()) return replayOf(consumer, key, existing.get(), request);
            throw e; // the error handler names the violated rule
        }
    }

    private AppointmentView createIn(String consumer, String key, CreateAppointment request, ClientContact contact) {
        Optional<AppointmentView> existing = reads.byIdempotency(consumer, key);
        if (existing.isPresent()) return replayOf(consumer, key, existing.get(), request);

        Visit visit = slots.loadVisit(request.serviceIds());
        slots.lockSalon(visit.partnerId());
        existing = reads.byIdempotency(consumer, key);
        if (existing.isPresent()) return replayOf(consumer, key, existing.get(), request);
        visit = slots.loadVisit(request.serviceIds()); // a service or salon may have been suspended before the lock

        slots.lockConsumer(consumer);
        requireBelowLimit(consumer);
        slots.validateSlot(new SlotQuery(visit.partnerId(), visit.zone(), visit.occupiedMinutes(), request.specialistId(), null, request.serviceIds()),
                request.slotStart().toInstant(), settings.minLead());
        // The order belongs to the city of the service; there is no default city.
        String city = visit.primary().city();
        routing.ifAvailable(r -> r.requireWritableCity(city));
        calendar.claimNew(consumer, key, request.slotStart().toInstant(),
                request.slotStart().toInstant().plusSeconds(visit.occupiedMinutes() * 60L));
        // Under the consumer lock: the visits held on the other shards count towards the same limit.
        calendar.requireBelowAcrossShards(consumer, clock.instant(), settings.maxLivePerConsumer());
        UUID id = UUID.randomUUID();
        writes.insertPending(id, consumer, key, request, visit, contact);
        writes.addEvent(id, "consumer", consumer, "create", null, "pending", null);
        return reads.requiredScoped(AppointmentScope.consumer(consumer, id), Languages.DEFAULT, true);
    }

    private AppointmentView replayOf(String consumer, String key, AppointmentView existing, CreateAppointment request) {
        boolean same = reads.fingerprint(consumer, key)
                .map(request.fingerprint()::equals)
                .orElseGet(() -> request.serviceIds().equals(List.of(existing.serviceId()))
                        && Objects.equals(existing.specialistId(), request.specialistId())
                        && existing.slotStart().toInstant().equals(request.slotStart().toInstant()));
        if (!same) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "idempotency_key_reused", "The Idempotency-Key was used for a different request");
        }
        return existing;
    }

    @Transactional(readOnly = true)
    public ListSlice<AppointmentView> appointments(String consumer, String language, String status, ListWindow window) {
        return reads.consumerAppointments(consumer, language, AppointmentLifecycle.checkedStatus(status), window);
    }

    @Transactional(readOnly = true)
    public AppointmentView appointment(String consumer, UUID id, String language) {
        return reads.requiredScoped(AppointmentScope.consumer(consumer, id), language, true);
    }

    @Transactional
    public AppointmentView cancel(String consumer, UUID id, String reason, Integer expectedVersion) {
        AppointmentScope scope = AppointmentScope.consumer(consumer, id);
        writes.lock(scope); // the cancel window depends on the status, which must not change under us
        AppointmentView current = reads.requiredScoped(scope, Languages.DEFAULT, true);
        requireMayChange(current, AppointmentTransition.CONSUMER_CANCEL.allows(current.status()));
        return transitions.apply(scope, current, AppointmentTransition.CONSUMER_CANCEL, AppointmentTransition.CONSUMER_CANCEL.to(),
                consumer, null, Inputs.blankToNull(reason), true, Languages.DEFAULT, true, expectedVersion);
    }

    @Transactional
    public AppointmentView reschedule(String consumer, UUID id, OffsetDateTime newSlot, Integer expectedVersion) {
        AppointmentScope scope = AppointmentScope.consumer(consumer, id);
        AppointmentView current = reads.requiredScoped(scope, Languages.DEFAULT, true);
        requireMayChange(current, AppointmentTransition.CONSUMER_CANCEL.allows(current.status()));
        return transitions.reschedule(scope, current, "consumer", consumer, newSlot.toInstant(), null, Languages.DEFAULT, true,
                expectedVersion, settings.minLead());
    }

    @Transactional(readOnly = true)
    public CancellationPolicy cancellationPolicy(String consumer, UUID id) {
        AppointmentView current = reads.requiredScoped(AppointmentScope.consumer(consumer, id), Languages.DEFAULT, true);
        boolean open = AppointmentTransition.CONSUMER_CANCEL.allows(current.status())
                && VisitTiming.consumerMayChange(current.status(), current.slotStart().toInstant(), clock.instant(),
                        settings.cancelWindow());
        OffsetDateTime until = open && !"pending".equals(current.status())
                ? current.slotStart().minus(settings.cancelWindow()) : null;
        return new CancellationPolicy(open, open, until);
    }

    /** A status that allows no change keeps answering invalid_state. */
    private void requireMayChange(AppointmentView current, boolean statusAllows) {
        if (statusAllows) {
            VisitTiming.requireConsumerMayChange(current.status(), current.slotStart().toInstant(), clock.instant(),
                    settings.cancelWindow());
        }
    }

    /** Unanswered or upcoming bookings one account may hold, so that one account cannot fill calendars. */
    private void requireBelowLimit(String consumer) {
        if (slotReads.liveBookings(consumer, clock.instant()) >= settings.maxLivePerConsumer()) {
            throw new ApiException(HttpStatus.CONFLICT, "booking_limit_reached", "Too many upcoming bookings");
        }
    }

    @Transactional
    public AppointmentView confirmCompletion(String consumer, UUID id) {
        AppointmentScope scope = AppointmentScope.consumer(consumer, id);
        AppointmentView current = reads.requiredScoped(scope, Languages.DEFAULT, true);
        AppointmentLifecycle.requireCompleted(current.status());
        writes.confirmCompletion(id, consumer);
        return reads.requiredScoped(scope, Languages.DEFAULT, true);
    }

    /** Guard for follow-ups of a finished visit; joins the caller's transaction. */
    void requireCompleted(String consumer, UUID id) {
        AppointmentLifecycle.requireCompleted(reads.requiredScoped(AppointmentScope.consumer(consumer, id), Languages.DEFAULT, true).status());
    }
}
