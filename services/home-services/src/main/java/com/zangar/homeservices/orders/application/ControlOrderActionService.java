package com.zangar.homeservices.orders.application;

import com.zangar.homeservices.booking.application.BookingAccess;
import com.zangar.homeservices.booking.application.BookingService;
import com.zangar.homeservices.booking.application.BookingSlotService;
import com.zangar.homeservices.booking.domain.BookingTime;
import com.zangar.homeservices.booking.infrastructure.BookingEventRepository;
import com.zangar.homeservices.booking.infrastructure.BookingRepository;
import com.zangar.homeservices.web.ApiException;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.OffsetDateTime;
import java.util.HexFormat;
import java.util.Set;
import java.util.UUID;
import java.util.regex.Pattern;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Operator cancel and reschedule of an order (slots 045, 046; ADR-018). Both go through the existing order state machine
 * ({@link BookingService}), never a direct status write, so the booking_event trigger notifies the parties. An explicit
 * reason, an idempotency key and an audit row are mandatory.
 */
@Service
public class ControlOrderActionService {
    public record Result(UUID orderId, String action, String status, String slotStart, boolean replayed) {}

    static final Set<String> CATEGORIES = Set.of("changed_plans", "wrong_time_or_address", "price", "specialist_request", "no_longer_needed", "other");
    private static final Pattern KEY = Pattern.compile("^[A-Za-z0-9_-]{8,64}$");

    /** Operator cancel until the work has started (in_progress goes through the dispute flow). */
    static final Set<String> CANCELLABLE = Set.of("pending", "confirmed", "assigned", "accepted", "en_route", "arrived");
    static final Set<String> RESCHEDULABLE = BookingService.RESCHEDULABLE;
    private static final BookingRepository.Scope ALL = new BookingRepository.Scope(null, null, null);

    private final BookingRepository repo;
    private final BookingEventRepository events;
    private final BookingSlotService availability;
    private final JdbcClient jdbc;

    public ControlOrderActionService(BookingRepository repo, BookingEventRepository events, BookingSlotService availability, JdbcClient jdbc) {
        this.repo = repo;
        this.events = events;
        this.availability = availability;
        this.jdbc = jdbc;
    }

    /** Guarded transition plus its history event: the same machine the other actors use, with actor role control. */
    private void doCancel(String actor, UUID id, String category, String note) {
        String before = repo.statusOf(ALL, id).orElseThrow(BookingAccess::notFound);
        if (!repo.transition(ALL, id, CANCELLABLE, "cancelled", BookingRepository.KEEP)) {
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "The request can no longer be cancelled");
        }
        events.addEvent(id, "control", actor, "cancel", before, "cancelled", note);
        repo.setCancelReasonCategory(id, category);
    }

    private void doReschedule(String actor, UUID id, OffsetDateTime requested) {
        String before = repo.statusOf(ALL, id).orElseThrow(BookingAccess::notFound);
        var offer = repo.offerForReschedule(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found"));
        var slot = requested.toInstant();
        availability.requireAvailable(offer, slot, id);
        String to = before.equals("accepted") ? "assigned" : before; // the specialist must confirm the new time
        try {
            if (!repo.reschedule(ALL, id, RESCHEDULABLE, to, slot)) {
                throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "The request can no longer be rescheduled");
            }
        } catch (org.springframework.dao.DuplicateKeyException e) {
            throw new ApiException(HttpStatus.CONFLICT, "slot_taken", "The slot is no longer available");
        }
        events.addEvent(id, "control", actor, "reschedule", before, to, BookingRepository.iso(slot));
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

    private record Ledger(String action, String hash, UUID booking) {}

    /** Claims the key inside the action transaction. Returns true when this call owns it; a replay returns false. */
    private boolean claim(String actor, String idemKey, UUID id, String action, String hash, String reason, String expectedAction) {
        int n = jdbc.sql("""
                INSERT INTO control_order_action (actor_subject, idempotency_key, booking_id, action, request_hash, reason)
                VALUES (:a, :k, :b, :act, :h, :r) ON CONFLICT DO NOTHING""")
                .param("a", actor).param("k", idemKey).param("b", id).param("act", action).param("h", hash).param("r", reason).update();
        if (n == 1) return true;
        Ledger l = jdbc.sql("SELECT action, request_hash, booking_id FROM control_order_action WHERE actor_subject = :a AND idempotency_key = :k")
                .param("a", actor).param("k", idemKey).query((rs, i) -> new Ledger(rs.getString(1), rs.getString(2), rs.getObject(3, UUID.class))).single();
        if (!l.action().equals(expectedAction) || !l.hash().equals(hash) || !l.booking().equals(id)) {
            throw new ApiException(HttpStatus.CONFLICT, "idempotency_conflict", "This Idempotency-Key was used for a different request");
        }
        return false;
    }

    private Result view(UUID id, String action, boolean replayed) {
        return jdbc.sql("SELECT status, slot_start FROM booking_request WHERE id = :id").param("id", id)
                .query((rs, i) -> new Result(id, action, rs.getString(1), BookingTime.iso(rs.getObject(2, OffsetDateTime.class)), replayed)).optional()
                .orElseThrow(BookingAccess::notFound);
    }

    @Transactional
    public Result cancel(String actor, String idemKey, UUID id, String category, String reasonText) {
        key(idemKey);
        String note = reason(reasonText);
        if (category == null || !CATEGORIES.contains(category)) throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_category", "Unknown cancellation category");
        // Serialise the operator actions of one order so two operators cannot interleave on it.
        jdbc.sql("SELECT id FROM booking_request WHERE id = :id FOR UPDATE").param("id", id).query(UUID.class).optional().orElseThrow(BookingAccess::notFound);
        if (!claim(actor, idemKey, id, "cancel", hash("cancel", id.toString(), category, note), note, "cancel")) return view(id, "cancel", true);
        doCancel(actor, id, category, note);
        return view(id, "cancel", false);
    }

    @Transactional
    public Result reschedule(String actor, String idemKey, UUID id, OffsetDateTime slot, String reasonText) {
        key(idemKey);
        String note = reason(reasonText);
        if (slot == null) throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_slot", "A new slot is required");
        jdbc.sql("SELECT id FROM booking_request WHERE id = :id FOR UPDATE").param("id", id).query(UUID.class).optional().orElseThrow(BookingAccess::notFound);
        if (!claim(actor, idemKey, id, "reschedule", hash("reschedule", id.toString(), slot.toInstant().toString(), note), note, "reschedule")) return view(id, "reschedule", true);
        doReschedule(actor, id, slot);
        return view(id, "reschedule", false);
    }
}
