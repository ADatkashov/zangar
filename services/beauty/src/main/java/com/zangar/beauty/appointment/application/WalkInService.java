package com.zangar.beauty.appointment.application;

import com.zangar.beauty.appointment.domain.AppointmentView;
import com.zangar.beauty.appointment.domain.CreateAppointment;
import com.zangar.beauty.appointment.domain.SlotQuery;
import com.zangar.beauty.appointment.domain.Visit;
import com.zangar.beauty.appointment.infrastructure.AppointmentReadRepository;
import com.zangar.beauty.appointment.infrastructure.AppointmentScope;
import com.zangar.beauty.appointment.infrastructure.AppointmentWriteRepository;
import com.zangar.beauty.catalog.domain.Languages;
import com.zangar.beauty.clientcontact.domain.ClientContact;
import com.zangar.beauty.web.ApiException;
import java.time.Duration;
import java.util.UUID;
import java.util.regex.Pattern;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * The salon books someone who has no account. The visit is confirmed at once; the typed phone is masked before it is
 * stored and marked as the salon's own, unverified, information.
 */
@Service
public class WalkInService {
    private static final Pattern KEY = Pattern.compile("[A-Za-z0-9_-]{8,64}");
    /** A visit that has just begun can still be entered. */
    private static final Duration STARTED_ALREADY = Duration.ofMinutes(30);

    private final SlotsService slots;
    private final AppointmentReadRepository reads;
    private final AppointmentWriteRepository writes;

    WalkInService(SlotsService slots, AppointmentReadRepository reads, AppointmentWriteRepository writes) {
        this.slots = slots;
        this.reads = reads;
        this.writes = writes;
    }

    @Transactional
    public AppointmentView create(UUID partnerId, String actor, String key, CreateAppointment request,
                                  String clientName, String clientPhone) {
        if (key == null || !KEY.matcher(key).matches()) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "idempotency_key_required", "A valid Idempotency-Key header is required");
        }
        if (clientPhone != null && !clientPhone.isBlank() && ClientContact.mask(clientPhone) == null) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "The phone number is not complete");
        }
        String subject = "walkin:" + partnerId + ":" + key;
        slots.lockSalon(partnerId);
        var existing = reads.byIdempotency(subject, key);
        if (existing.isPresent()) {
            if (!reads.fingerprint(subject, key).map(request.fingerprint()::equals).orElse(false)) {
                throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "idempotency_key_reused",
                        "The Idempotency-Key was used for a different request");
            }
            return reads.requiredScoped(AppointmentScope.partner(partnerId, existing.get().id()), Languages.DEFAULT, false);
        }
        Visit visit = slots.loadVisit(request.serviceIds());
        if (!visit.partnerId().equals(partnerId)) {
            throw new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found");
        }
        slots.validateSlot(new SlotQuery(partnerId, visit.zone(), visit.occupiedMinutes(), request.specialistId(), null, request.serviceIds()),
                request.slotStart().toInstant(), STARTED_ALREADY.negated());
        UUID id = UUID.randomUUID();
        writes.insertFromSalon(id, subject, key, request, visit, ClientContact.of(clientName, clientPhone, "salon"));
        writes.addEvent(id, "business", actor, "create", null, "confirmed", null);
        // A named master hears about it the same way as about any assignment.
        if (request.specialistId() != null) writes.addEvent(id, "business", actor, "assign", "confirmed", "assigned", null);
        return reads.requiredScoped(AppointmentScope.partner(partnerId, id), Languages.DEFAULT, false);
    }
}
