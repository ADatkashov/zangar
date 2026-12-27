package com.zangar.beauty.appointment.application;

import com.zangar.beauty.appointment.domain.AppointmentLifecycle;
import com.zangar.beauty.appointment.domain.AppointmentTransition;
import com.zangar.beauty.appointment.domain.AppointmentView;
import com.zangar.beauty.appointment.domain.CreateAppointment;
import com.zangar.beauty.appointment.domain.ServiceContext;
import com.zangar.beauty.appointment.infrastructure.AppointmentReadRepository;
import com.zangar.beauty.appointment.infrastructure.AppointmentScope;
import com.zangar.beauty.appointment.infrastructure.AppointmentWriteRepository;
import com.zangar.beauty.catalog.domain.Languages;
import com.zangar.beauty.web.ApiException;
import com.zangar.beauty.web.Inputs;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Objects;
import java.util.Optional;
import java.util.UUID;
import java.util.regex.Pattern;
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

    private final AppointmentReadRepository reads;
    private final AppointmentWriteRepository writes;
    private final AppointmentTransitions transitions;
    private final SlotsService slots;
    private final TransactionTemplate tx;

    ClientAppointmentService(AppointmentReadRepository reads, AppointmentWriteRepository writes,
                             AppointmentTransitions transitions, SlotsService slots, PlatformTransactionManager txManager) {
        this.reads = reads;
        this.writes = writes;
        this.transitions = transitions;
        this.slots = slots;
        this.tx = new TransactionTemplate(txManager);
    }

    public AppointmentView create(String consumer, String key, CreateAppointment request) {
        if (key == null || !IDEMPOTENCY_KEY.matcher(key).matches()) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "idempotency_key_required", "A valid Idempotency-Key header is required");
        }
        try {
            return tx.execute(status -> createIn(consumer, key, request));
        } catch (DataIntegrityViolationException e) {
            Optional<AppointmentView> existing = reads.byIdempotency(consumer, key);
            if (existing.isPresent()) return replayOf(existing.get(), request);
            throw new ApiException(HttpStatus.CONFLICT, "slot_taken", "The slot is no longer available");
        }
    }

    private AppointmentView createIn(String consumer, String key, CreateAppointment request) {
        Optional<AppointmentView> existing = reads.byIdempotency(consumer, key);
        if (existing.isPresent()) return replayOf(existing.get(), request);

        ServiceContext service = slots.loadBookableService(request.serviceId());
        slots.validateSlot(service, request.specialistId(), request.slotStart(), null);
        UUID id = UUID.randomUUID();
        writes.insertPending(id, consumer, key, request, service);
        writes.addEvent(id, "consumer", consumer, "create", null, "pending", null);
        return reads.requiredScoped(AppointmentScope.consumer(consumer, id), Languages.DEFAULT, true);
    }

    private AppointmentView replayOf(AppointmentView existing, CreateAppointment request) {
        boolean same = existing.serviceId().equals(request.serviceId())
                && Objects.equals(existing.specialistId(), request.specialistId())
                && existing.slotStart().toInstant().equals(request.slotStart().toInstant());
        if (!same) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "idempotency_key_reused", "The Idempotency-Key was used for a different request");
        }
        return existing;
    }

    @Transactional(readOnly = true)
    public List<AppointmentView> appointments(String consumer, String language, String status) {
        return reads.consumerAppointments(consumer, language, AppointmentLifecycle.checkedStatus(status));
    }

    @Transactional(readOnly = true)
    public AppointmentView appointment(String consumer, UUID id, String language) {
        return reads.requiredScoped(AppointmentScope.consumer(consumer, id), language, true);
    }

    @Transactional
    public AppointmentView cancel(String consumer, UUID id, String reason) {
        AppointmentScope scope = AppointmentScope.consumer(consumer, id);
        AppointmentView current = reads.requiredScoped(scope, Languages.DEFAULT, true);
        return transitions.apply(scope, current, AppointmentTransition.CONSUMER_CANCEL, AppointmentTransition.CONSUMER_CANCEL.to(),
                consumer, null, Inputs.blankToNull(reason), true, Languages.DEFAULT, true);
    }

    @Transactional
    public AppointmentView reschedule(String consumer, UUID id, OffsetDateTime newSlot) {
        AppointmentScope scope = AppointmentScope.consumer(consumer, id);
        AppointmentView current = reads.requiredScoped(scope, Languages.DEFAULT, true);
        return transitions.reschedule(scope, current, "consumer", consumer, newSlot.toInstant(), current.specialistId(), Languages.DEFAULT, true);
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
