package com.zangar.homeservices.booking;

import com.zangar.homeservices.booking.BookingRepository.Offer;
import com.zangar.homeservices.booking.Dtos.*;
import com.zangar.homeservices.web.ApiException;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.OffsetDateTime;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import java.util.regex.Pattern;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class BookingService {
    private static final Logger log = LoggerFactory.getLogger(BookingService.class);
    static final ZoneId ZONE = BookingRepository.ZONE;
    static final int HORIZON_DAYS = 60;
    private static final Pattern KEY = Pattern.compile("^[A-Za-z0-9_-]{8,64}$");
    private static final Set<String> STATUSES = Set.of("pending", "confirmed", "declined", "cancelled");

    private final BookingRepository repo;
    private final Clock clock;

    BookingService(BookingRepository repo, Clock clock) {
        this.repo = repo;
        this.clock = clock;
    }

    // ---- consumer: catalog -------------------------------------------------------------------------------------

    public List<ServiceView> services(String city) { return repo.activeOffers(city); }

    public ServiceView service(UUID id) {
        return repo.activeOffer(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found"));
    }

    /** Every grid slot of the day is returned; busy and past slots are marked unavailable, never hidden. */
    public List<SlotView> slots(UUID serviceId, LocalDate date) {
        Offer offer = repo.offerForBooking(serviceId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found"));
        LocalDate today = LocalDate.now(clock.withZone(ZONE));
        if (date.isBefore(today) || date.isAfter(today.plusDays(HORIZON_DAYS))) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "date_out_of_range", "Date is outside the booking window");
        }
        List<Instant> grid = grid(offer, date);
        if (grid.isEmpty()) return List.of();
        Set<Instant> busy = repo.liveSlots(offer.id(), grid.get(0), grid.get(grid.size() - 1).plusSeconds(1));
        Instant now = clock.instant();
        List<SlotView> out = new ArrayList<>();
        for (Instant s : grid) {
            out.add(new SlotView(BookingRepository.iso(s), s.isAfter(now) && !busy.contains(s)));
        }
        return out;
    }

    static List<Instant> grid(Offer o, LocalDate date) {
        List<Instant> out = new ArrayList<>();
        LocalTime t = o.workStart();
        while (!t.plusMinutes(o.slotMinutes()).isAfter(o.workEnd()) && t.plusMinutes(o.slotMinutes()).isAfter(t)) {
            out.add(ZonedDateTime.of(date, t, ZONE).toInstant());
            t = t.plusMinutes(o.slotMinutes());
        }
        return out;
    }

    // ---- consumer: bookings ------------------------------------------------------------------------------------

    public record Created(BookingView view, boolean replay) {}

    @Transactional
    public Created create(String consumer, String key, CreateBooking req) {
        if (key == null || !KEY.matcher(key).matches()) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "idempotency_key_required", "A valid Idempotency-Key header is required");
        }
        var existing = repo.byIdempotency(consumer, key);
        if (existing.isPresent()) return replayOf(existing.get(), req);

        Offer offer = repo.offerForBooking(req.serviceId())
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found"));
        Instant slot = req.slot().toInstant();
        LocalDate day = slot.atZone(ZONE).toLocalDate();
        LocalDate today = LocalDate.now(clock.withZone(ZONE));
        if (!slot.isAfter(clock.instant()) || day.isAfter(today.plusDays(HORIZON_DAYS)) || !grid(offer, day).contains(slot)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_slot", "The slot is not offered by this service");
        }
        try {
            UUID id = repo.insertBooking(offer, consumer, slot, req, key);
            return new Created(repo.consumerBooking(consumer, id).orElseThrow(), false);
        } catch (DuplicateKeyException e) {
            String msg = String.valueOf(e.getMostSpecificCause().getMessage());
            if (msg.contains("uq_booking_idempotency")) { // concurrent retry with the same key
                return replayOf(repo.byIdempotency(consumer, key).orElseThrow(), req);
            }
            log.info("booking rejected: slot already taken");
            throw new ApiException(HttpStatus.CONFLICT, "slot_taken", "The slot is no longer available");
        }
    }

    private Created replayOf(BookingRepository.Row row, CreateBooking req) {
        BookingView v = row.view();
        boolean same = v.serviceId().equals(req.serviceId())
                && OffsetDateTime.parse(v.slot()).toInstant().equals(req.slot().toInstant())
                && v.street().equals(req.street().strip()) && v.apartment().equals(req.apartment().strip());
        if (!same) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "idempotency_key_reused", "The Idempotency-Key was used for a different request");
        }
        return new Created(v, true);
    }

    public List<BookingView> mine(String consumer) { return repo.consumerBookings(consumer); }

    public BookingView mine(String consumer, UUID id) {
        return repo.consumerBooking(consumer, id).orElseThrow(BookingService::notFound);
    }

    @Transactional
    public BookingView cancel(String consumer, UUID id) {
        if (!repo.consumerCancel(consumer, id)) {
            repo.consumerBooking(consumer, id).orElseThrow(BookingService::notFound);
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "The request can no longer be cancelled");
        }
        return repo.consumerBooking(consumer, id).orElseThrow();
    }

    private static ApiException notFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "booking_not_found", "Booking request not found");
    }

    // ---- partner (tenant = partner of the caller) ----------------------------------------------------------------

    private UUID partner(String subject) {
        return repo.partnerOf(subject).orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN, "not_a_partner", "No partner account is linked"));
    }

    public List<PartnerBookingView> partnerBookings(String subject, String status) {
        if (status != null && !STATUSES.contains(status)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Request validation failed");
        }
        return repo.partnerBookings(partner(subject), status);
    }

    @Transactional
    public PartnerBookingView decide(String subject, UUID id, boolean confirm) {
        UUID partner = partner(subject);
        if (!repo.partnerDecide(partner, id, confirm ? "confirmed" : "declined")) {
            // Another tenant's request is indistinguishable from a missing one.
            repo.partnerBooking(partner, id).orElseThrow(BookingService::notFound);
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "Only a pending request can be decided");
        }
        return repo.partnerBooking(partner, id).orElseThrow();
    }

    @Transactional
    public ServiceView createOffer(String subject, CreateOffer req) {
        UUID partner = partner(subject);
        LocalTime ws = req.workStart() == null ? LocalTime.of(9, 0) : req.workStart();
        LocalTime we = req.workEnd() == null ? LocalTime.of(20, 0) : req.workEnd();
        int slot = req.slotMinutes() == null ? 60 : req.slotMinutes();
        if (!we.isAfter(ws) || Duration.between(ws, we).toMinutes() < slot) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_hours", "Working hours must fit at least one slot");
        }
        return service(repo.createOffer(partner, req));
    }

    /** Idempotent. Only the owning partner can deactivate; another tenant's offer is indistinguishable from a missing one. */
    @Transactional
    public ServiceView deactivateOffer(String subject, UUID id) {
        UUID partner = partner(subject);
        repo.deactivateOffer(partner, id);
        return repo.offerOf(partner, id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found"));
    }

    public List<ServiceView> partnerOffers(String subject) { return repo.offersOf(partner(subject)); }

    // ---- control ---------------------------------------------------------------------------------------------

    @Transactional
    public PartnerView createPartner(CreatePartner req) {
        try {
            return new PartnerView(repo.createPartner(req.name().strip(), req.memberSubject().strip()), req.name().strip());
        } catch (DuplicateKeyException e) {
            throw new ApiException(HttpStatus.CONFLICT, "already_linked", "The subject already belongs to a partner");
        }
    }
}
