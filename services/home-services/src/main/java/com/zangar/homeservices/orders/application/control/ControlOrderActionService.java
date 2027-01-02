package com.zangar.homeservices.orders.application.control;

import com.zangar.homeservices.booking.domain.OrderClosed;
import org.springframework.context.ApplicationEventPublisher;
import com.zangar.homeservices.booking.application.BookingAccess;
import com.zangar.homeservices.booking.application.BookingRecords;
import com.zangar.homeservices.booking.application.BookingSlotService;
import com.zangar.homeservices.booking.domain.BookingLifecycle;
import com.zangar.homeservices.booking.domain.BookingScope;
import com.zangar.homeservices.orders.application.ControlOrderDtos.Result;
import com.zangar.homeservices.orders.infrastructure.ControlOrderActionRepository;
import com.zangar.homeservices.shared.ControlEventLog;
import com.zangar.homeservices.shared.WireTime;
import com.zangar.homeservices.web.ApiException;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.OffsetDateTime;
import java.util.HexFormat;
import java.util.Set;
import java.util.UUID;
import java.util.regex.Pattern;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Operator cancel and reschedule of an order (slots 045, 046; ADR-018). Both go through the existing order state machine
 * ({@link BookingLifecycle}), never a direct status write, so the booking_event trigger notifies the parties. An explicit
 * reason, an idempotency key and an audit row are mandatory.
 */
@Service
public class ControlOrderActionService {
    static final Set<String> CATEGORIES = Set.of("changed_plans", "wrong_time_or_address", "price", "specialist_request", "no_longer_needed", "other");
    private static final Pattern KEY = Pattern.compile("^[A-Za-z0-9_-]{8,64}$");

    /** Operator cancel until the work has started (in_progress goes through the dispute flow). */
    static final Set<String> CANCELLABLE = Set.of("pending", "confirmed", "assigned", "accepted", "en_route", "arrived");
    static final Set<String> RESCHEDULABLE = BookingLifecycle.RESCHEDULABLE;
    private static final BookingScope ALL = new BookingScope(null, null, null);

    private final BookingRecords bookings;
    private final BookingSlotService availability;
    private final ControlOrderActionRepository repo;
    private final ControlEventLog audit;

    private final ApplicationEventPublisher published;

    ControlOrderActionService(BookingRecords bookings, BookingSlotService availability, ControlOrderActionRepository repo,
                              ControlEventLog audit, ApplicationEventPublisher published) {
        this.published = published;
        this.bookings = bookings;
        this.availability = availability;
        this.repo = repo;
        this.audit = audit;
    }

    /** Guarded transition plus its history event: the same machine the other actors use, with actor role control. */
    private void doCancel(String actor, UUID id, String category, String note) {
        String before = bookings.statusOf(ALL, id).orElseThrow(BookingAccess::notFound);
        if (!bookings.transition(ALL, id, CANCELLABLE, "cancelled", BookingLifecycle.KEEP)) {
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "The request can no longer be cancelled");
        }
        bookings.addEvent(id, "control", actor, "cancel", before, "cancelled", note);
        bookings.setCancelReasonCategory(id, category);
        published.publishEvent(new OrderClosed(id));
    }

    private void doReschedule(String actor, UUID id, OffsetDateTime requested) {
        String before = bookings.statusOf(ALL, id).orElseThrow(BookingAccess::notFound);
        var offer = bookings.offerForReschedule(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found"));
        var slot = requested.toInstant();
        availability.requireAvailable(offer, slot, id);
        availability.requireAssignedSpecialistFree(id, slot, offer.slotMinutes());
        String to = before.equals("accepted") ? "assigned" : before; // the specialist must confirm the new time
        try {
            if (!bookings.reschedule(ALL, id, RESCHEDULABLE, to, slot)) {
                throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "The request can no longer be rescheduled");
            }
        } catch (org.springframework.dao.DuplicateKeyException e) {
            throw new ApiException(HttpStatus.CONFLICT, "slot_taken", "The slot is no longer available");
        }
        bookings.addEvent(id, "control", actor, "reschedule", before, to, WireTime.iso(slot));
    }

    static String reason(String value) {
        String r = value == null ? "" : value.strip();
        if (r.length() < 5 || r.length() > 300) throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_reason", "The reason must be 5 to 300 characters");
        return r;
    }

    private static String key(String value) {
        if (value == null || !KEY.matcher(value).matches()) throw new ApiException(HttpStatus.BAD_REQUEST, "invalid_idempotency_key", "Idempotency-Key must be 8 to 64 URL-safe characters");
        return value;
    }

    private static String hash(String... parts) {
        try {
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(String.join("\u0000", parts).getBytes(StandardCharsets.UTF_8)));
        } catch (java.security.NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
    }

    /** Claims the key inside the action transaction. Returns true when this call owns it; a replay returns false. */
    private boolean claim(String actor, String idemKey, UUID id, String action, String hash, String reason, String expectedAction) {
        if (repo.claim(actor, idemKey, id, action, hash, reason)) return true;
        var l = repo.ledger(actor, idemKey);
        if (!l.action().equals(expectedAction) || !l.hash().equals(hash) || !l.booking().equals(id)) {
            throw new ApiException(HttpStatus.CONFLICT, "idempotency_conflict", "This Idempotency-Key was used for a different request");
        }
        return false;
    }

    private Result view(UUID id, String action, boolean replayed) {
        return repo.result(id, action, replayed).orElseThrow(BookingAccess::notFound);
    }

    @Transactional
    public Result cancel(Jwt operator, String idemKey, UUID id, String category, String reasonText) {
        String actor = operator.getSubject();
        key(idemKey);
        String note = reason(reasonText);
        if (category == null || !CATEGORIES.contains(category)) throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_category", "Unknown cancellation category");
        // Serialise the operator actions of one order so two operators cannot interleave on it.
        repo.lockOrder(id).orElseThrow(BookingAccess::notFound);
        if (!claim(actor, idemKey, id, "cancel", hash("cancel", id.toString(), category, note), note, "cancel")) return view(id, "cancel", true);
        doCancel(actor, id, category, note);
        Result result = view(id, "cancel", false);
        audit.record(operator, "order.cancel", id); // a replay returned above and is not audited again
        return result;
    }

    @Transactional
    public Result reschedule(Jwt operator, String idemKey, UUID id, OffsetDateTime slot, String reasonText) {
        String actor = operator.getSubject();
        key(idemKey);
        String note = reason(reasonText);
        if (slot == null) throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_slot", "A new slot is required");
        repo.lockOrder(id).orElseThrow(BookingAccess::notFound);
        if (!claim(actor, idemKey, id, "reschedule", hash("reschedule", id.toString(), slot.toInstant().toString(), note), note, "reschedule")) return view(id, "reschedule", true);
        doReschedule(actor, id, slot);
        Result result = view(id, "reschedule", false);
        audit.record(operator, "order.reschedule", id);
        return result;
    }
}
