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
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

@Service
public class BookingService {
    private static final Logger log = LoggerFactory.getLogger(BookingService.class);
    static final ZoneId ZONE = BookingRepository.ZONE;
    static final int HORIZON_DAYS = 60;
    /** B1: a new request must be decided within this window or the server auto-declines it. */
    static final Duration DECISION_WINDOW = Duration.ofMinutes(30);
    private static final Pattern KEY = Pattern.compile("^[A-Za-z0-9_-]{8,64}$");
    private static final Set<String> STATUSES = Set.of("pending", "confirmed", "declined", "cancelled", "assigned", "accepted",
            "en_route", "arrived", "in_progress", "completed");

    // The order state machine. Each action lists the statuses it may start from; everything else is invalid_state (409).
    // pending -> confirmed|declined (business) -> assigned (business) -> accepted (pro) -> en_route -> arrived -> in_progress -> completed (pro)
    // cancel: consumer before the master leaves, business until the work starts; the pro can hand a job back (-> confirmed).
    static final Set<String> CONSUMER_CANCEL = Set.of("pending", "confirmed", "assigned", "accepted");
    static final Set<String> BUSINESS_CANCEL = Set.of("confirmed", "assigned", "accepted", "en_route", "arrived");
    static final Set<String> RESCHEDULABLE = Set.of("pending", "confirmed", "assigned", "accepted");

    private final BookingRepository repo;
    private final Clock clock;
    private final PhotoStorage storage;
    private final TransactionTemplate tx;
    private final CallProvider calls;
    private final com.zangar.homeservices.account.IdentityAdminClient identities;
    private final InviteNotifier invites;

    BookingService(BookingRepository repo, Clock clock, PhotoStorage storage, PlatformTransactionManager txManager, CallProvider calls,
                   com.zangar.homeservices.account.IdentityAdminClient identities, InviteNotifier invites) {
        this.repo = repo;
        this.clock = clock;
        this.storage = storage;
        this.tx = new TransactionTemplate(txManager);
        this.calls = calls;
        this.identities = identities;
        this.invites = invites;
    }

    // ---- consumer: catalog -------------------------------------------------------------------------------------

    public List<ServiceView> services(String city, UUID category) { return repo.activeOffers(city, category); }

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
        List<Instant> grid = gridFor(offer, date);
        if (grid.isEmpty()) return List.of();
        Set<Instant> busy = repo.liveSlots(offer.id(), grid.get(0), grid.get(grid.size() - 1).plusSeconds(1));
        Instant now = clock.instant();
        List<SlotView> out = new ArrayList<>();
        for (Instant s : grid) {
            // A slot nobody can actually staff is shown unavailable, never hidden (B10 availability).
            boolean available = s.isAfter(now) && !busy.contains(s)
                    && repo.slotHasAvailableSpecialist(offer.partnerId(), s, offer.slotMinutes(), null);
            out.add(new SlotView(BookingRepository.iso(s), available));
        }
        return out;
    }

    /** The offer's grid narrowed by the partner's work schedule (no schedule rows = unchanged). */
    private List<Instant> gridFor(Offer o, LocalDate date) {
        List<ScheduleDay> schedule = repo.schedule(o.partnerId());
        if (schedule.isEmpty()) return grid(o, date);
        ScheduleDay day = schedule.stream().filter(d -> d.weekday() == date.getDayOfWeek().getValue()).findFirst().orElse(null);
        if (day == null) return List.of();
        LocalTime from = LocalTime.parse(day.start()), to = LocalTime.parse(day.end());
        return grid(o, date).stream().filter(i -> {
            LocalTime t = i.atZone(ZONE).toLocalTime();
            return !t.isBefore(from) && !t.plusMinutes(o.slotMinutes()).isAfter(to);
        }).toList();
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

    /**
     * The insert runs in its own transaction. A unique violation aborts that transaction in PostgreSQL, so the outcome (a concurrent
     * retry with the same key, or a taken slot) is classified afterwards, in a fresh read.
     */
    public Created create(String consumer, String key, CreateBooking req) {
        if (key == null || !KEY.matcher(key).matches()) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "idempotency_key_required", "A valid Idempotency-Key header is required");
        }
        try {
            return tx.execute(status -> createIn(consumer, key, req));
        } catch (DuplicateKeyException e) {
            String msg = String.valueOf(e.getMostSpecificCause().getMessage());
            if (msg.contains("uq_booking_idempotency")) { // concurrent retry with the same key
                return replayOf(repo.byIdempotency(consumer, key).orElseThrow(), req);
            }
            log.info("booking rejected: slot already taken");
            throw new ApiException(HttpStatus.CONFLICT, "slot_taken", "The slot is no longer available");
        }
    }

    private Created createIn(String consumer, String key, CreateBooking req) {
        var existing = repo.byIdempotency(consumer, key);
        if (existing.isPresent()) return replayOf(existing.get(), req);

        Offer offer = repo.offerForBooking(req.serviceId())
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found"));
        Instant slot = req.slot().toInstant();
        LocalDate day = slot.atZone(ZONE).toLocalDate();
        LocalDate today = LocalDate.now(clock.withZone(ZONE));
        if (!slot.isAfter(clock.instant()) || day.isAfter(today.plusDays(HORIZON_DAYS)) || !gridFor(offer, day).contains(slot)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_slot", "The slot is not offered by this service");
        }
        if (!repo.slotHasAvailableSpecialist(offer.partnerId(), slot, offer.slotMinutes(), null)) {
            throw new ApiException(HttpStatus.CONFLICT, "no_specialist_available", "No specialist is available at this time");
        }
        checkPoint(offer, req);
        List<UUID> photoIds = req.photoIds() == null ? List.of() : req.photoIds().stream().distinct().toList();
        if (req.photoIds() != null && photoIds.size() != req.photoIds().size()) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_photos", "A photo is listed twice");
        }
        UUID id = repo.insertBooking(offer, consumer, slot, req, key, clock.instant().plus(DECISION_WINDOW));
        if (!repo.attachProblemPhotos(consumer, id, photoIds)) {
            // not the customer's, not uploaded, or already used by another order: the whole request is refused and nothing is kept
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_photos", "A photo is missing, not uploaded or already used");
        }
        repo.addEvent(id, "consumer", consumer, "create", null, "pending", null);
        repo.deleteDraft(consumer, offer.id());
        return new Created(withImage(repo.consumerBooking(consumer, id).orElseThrow()), false);
    }

    /** A point needs both coordinates and must lie inside the city of the service. */
    private void checkPoint(Offer offer, CreateBooking req) {
        if ((req.latitude() == null) != (req.longitude() == null)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_address", "Latitude and longitude go together");
        }
        if (req.latitude() == null) return;
        var box = repo.cityBox(offer.city());
        if (box.isPresent() && !box.get().contains(req.latitude(), req.longitude())) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "address_outside_city", "The address is outside the city of the service");
        }
    }

    private BookingView withImage(BookingView v) {
        String url = null;
        try {
            var key = repo.offerImageKey(v.serviceId());
            if (key.isPresent()) url = storage.viewUrl(key.get()).url();
        } catch (ApiException e) {
            // no storage in this environment: the order is still valid without a picture
        }
        return new BookingView(v.id(), v.status(), v.serviceId(), v.serviceTitle(), v.slot(), v.street(), v.apartment(), v.note(),
                v.createdAt(), v.updatedAt(), v.version(), v.specialistName(), v.orderNumber(), v.urgent(), v.materialsNeeded(),
                v.priceType(), v.priceFrom(), v.currency(), v.latitude(), v.longitude(), v.entrance(), v.floor(), v.addressComment(),
                v.photoCount(), url, v.decisionDeadline(), v.cancelReasonCategory());
    }

    private Created replayOf(BookingRepository.Row row, CreateBooking req) {
        BookingView v = row.view();
        boolean same = v.serviceId().equals(req.serviceId())
                && OffsetDateTime.parse(v.slot()).toInstant().equals(req.slot().toInstant())
                && v.street().equals(req.street().strip()) && v.apartment().equals(req.apartment().strip())
                && v.urgent() == Boolean.TRUE.equals(req.urgent()) && v.materialsNeeded() == Boolean.TRUE.equals(req.materialsNeeded())
                && java.util.Objects.equals(v.note(), BookingRepository.blankToNull(req.note()))
                && java.util.Objects.equals(v.latitude(), req.latitude()) && java.util.Objects.equals(v.longitude(), req.longitude())
                && java.util.Objects.equals(v.entrance(), BookingRepository.blankToNull(req.entrance()))
                && java.util.Objects.equals(v.floor(), BookingRepository.blankToNull(req.floor()))
                && java.util.Objects.equals(v.addressComment(), BookingRepository.blankToNull(req.addressComment()))
                && v.photoCount() == (req.photoIds() == null ? 0 : req.photoIds().size())
                && repo.problemPhotosOf(v.id()).stream().map(BookingRepository.ProblemPhoto::id).collect(java.util.stream.Collectors.toSet())
                        .equals(req.photoIds() == null ? java.util.Set.<UUID>of() : new java.util.HashSet<>(req.photoIds()));
        if (!same) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "idempotency_key_reused", "The Idempotency-Key was used for a different request");
        }
        return new Created(withImage(v), true);
    }

    // ---- B1 decision deadline ----------------------------------------------------------------------------
    // The deadline is server-owned: the sweeper declines due pendings even when nobody is looking, and the
    // lazy paths below make a decision attempt lose deterministically instead of racing the sweeper.

    /** CAS-expires one request if its deadline passed; on success the audit event is the system auto-decline. */
    private boolean expireIfDue(UUID id) {
        if (!repo.expirePending(id, clock.instant())) return false;
        repo.addEvent(id, "system", "system", "auto_decline", "pending", "declined", "decision_deadline_expired");
        return true;
    }

    private int expireDue(UUID partnerId, String consumer) {
        int expired = 0;
        for (UUID id : repo.duePendingIds(clock.instant(), partnerId, consumer, 100)) {
            if (expireIfDue(id)) expired++;
        }
        return expired;
    }

    /** Sweeper entry point (DecisionDeadlineSweeper): declines every due pending request, bounded per run. */
    @Transactional
    public int expireDueDecisions() { return expireDue(null, null); }

    /** Structured B5 category for a cancellation touch: explicit category wins, free text alone reads as "other". */
    private static String cancelCategory(String category, String reason) {
        if (category != null && !category.isBlank()) return category.strip();
        return reason == null || reason.isBlank() ? null : "other";
    }

    @Transactional
    public List<BookingView> mine(String consumer) {
        expireDue(null, consumer);
        return repo.consumerBookings(consumer);
    }

    @Transactional
    public BookingView mine(String consumer, UUID id) {
        repo.consumerBooking(consumer, id).orElseThrow(BookingService::notFound);
        expireIfDue(id);
        return withImage(repo.consumerBooking(consumer, id).orElseThrow(BookingService::notFound));
    }

    /**
     * The optional reason is kept on the cancel event (at most 300 characters) and shown back to this customer only;
     * the structured category (B5) is what the partner and the specialist may see.
     */
    @Transactional
    public BookingView cancel(String consumer, UUID id, String reason, String category) {
        var scope = BookingRepository.Scope.ofConsumer(consumer);
        repo.statusOf(scope, id).orElseThrow(BookingService::notFound);
        expireIfDue(id);
        String detail = BookingRepository.blankToNull(reason);
        move(scope, id, "consumer", consumer, "cancel", CONSUMER_CANCEL, "cancelled", BookingRepository.KEEP, "The request can no longer be cancelled", detail);
        repo.setCancelReasonCategory(id, cancelCategory(category, detail));
        return repo.consumerBooking(consumer, id).orElseThrow();
    }

    @Transactional
    public BookingView reschedule(String consumer, UUID id, OffsetDateTime slot) {
        rescheduleTo(BookingRepository.Scope.ofConsumer(consumer), id, "consumer", consumer, slot);
        return repo.consumerBooking(consumer, id).orElseThrow();
    }

    @Transactional
    public List<TimelineEntry> timeline(String consumer, UUID id) {
        repo.consumerBooking(consumer, id).orElseThrow(BookingService::notFound);
        expireIfDue(id);
        return repo.timeline(id);
    }

    /**
     * One guarded transition + its audit event, in the caller's transaction. Absent or out-of-scope rows are 404 (another
     * tenant's row is indistinguishable from a missing one); a row in a status outside {@code from} is 409 invalid_state.
     */
    private void move(BookingRepository.Scope scope, UUID id, String role, String actor, String action, Set<String> from,
                      String to, UUID specialist, String conflictMessage) {
        move(scope, id, role, actor, action, from, to, specialist, conflictMessage, null);
    }

    private void move(BookingRepository.Scope scope, UUID id, String role, String actor, String action, Set<String> from,
                      String to, UUID specialist, String conflictMessage, String detail) {
        String before = repo.statusOf(scope, id).orElseThrow(BookingService::notFound);
        if (!repo.transition(scope, id, from, to, specialist)) {
            // lost a race or wrong state: re-read to report the truth, never to retry silently
            repo.statusOf(scope, id).orElseThrow(BookingService::notFound);
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", conflictMessage);
        }
        repo.addEvent(id, role, actor, action, before, to, detail);
    }

    private void rescheduleTo(BookingRepository.Scope scope, UUID id, String role, String actor, OffsetDateTime requested) {
        repo.statusOf(scope, id).orElseThrow(BookingService::notFound);
        expireIfDue(id);
        String before = repo.statusOf(scope, id).orElseThrow(BookingService::notFound);
        Offer offer = repo.offerForReschedule(id)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found"));
        Instant slot = requested.toInstant();
        LocalDate day = slot.atZone(ZONE).toLocalDate();
        LocalDate today = LocalDate.now(clock.withZone(ZONE));
        if (!slot.isAfter(clock.instant()) || day.isAfter(today.plusDays(HORIZON_DAYS)) || !gridFor(offer, day).contains(slot)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_slot", "The slot is not offered by this service");
        }
        if (!repo.slotHasAvailableSpecialist(offer.partnerId(), slot, offer.slotMinutes(), id)) {
            throw new ApiException(HttpStatus.CONFLICT, "no_specialist_available", "No specialist is available at this time");
        }
        // An accepted/assigned job goes back to `assigned`: the specialist must confirm the new time.
        String to = before.equals("accepted") ? "assigned" : before;
        try {
            if (!repo.reschedule(scope, id, RESCHEDULABLE, to, slot)) {
                throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "The request can no longer be rescheduled");
            }
        } catch (DuplicateKeyException e) {
            throw new ApiException(HttpStatus.CONFLICT, "slot_taken", "The slot is no longer available");
        }
        repo.addEvent(id, role, actor, "reschedule", before, to, BookingRepository.iso(slot)); // the new time, shown in the history
    }

    private static ApiException notFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "booking_not_found", "Booking request not found");
    }

    // ---- partner (tenant = partner of the caller) ----------------------------------------------------------------

    /** The caller's partner when their member role holds {@code permission} (ADR 015); 403 {@code insufficient_role} otherwise. */
    private UUID partner(String subject, com.zangar.homeservices.security.Permission permission) {
        var m = repo.membershipOf(subject).orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN, "not_a_partner", "No partner account is linked"));
        if (!com.zangar.homeservices.security.PartnerAccess.allows(m.role(), permission)) {
            throw new ApiException(HttpStatus.FORBIDDEN, "insufficient_role", "Your role does not allow this");
        }
        return m.partnerId();
    }

    /** A booking the caller may read: the whole company's for BOOKINGS_READ_ALL roles, only the linked specialist's for STAFF. */
    private PartnerBookingView readableBooking(String subject, UUID id) {
        var m = repo.membershipOf(subject).orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN, "not_a_partner", "No partner account is linked"));
        if (!com.zangar.homeservices.security.PartnerAccess.allows(m.role(), com.zangar.homeservices.security.Permission.BOOKINGS_READ)) {
            throw new ApiException(HttpStatus.FORBIDDEN, "insufficient_role", "Your role does not allow this");
        }
        var b = repo.partnerBooking(m.partnerId(), id).orElseThrow(BookingService::notFound);
        if (!com.zangar.homeservices.security.PartnerAccess.allows(m.role(), com.zangar.homeservices.security.Permission.BOOKINGS_READ_ALL)
                && !repo.memberSpecialist(subject).map(sp -> sp.equals(b.specialistId())).orElse(false)) {
            throw notFound();
        }
        return b;
    }

    private UUID partner(String subject) {
        return repo.partnerOf(subject).orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN, "not_a_partner", "No partner account is linked"));
    }

    @Transactional
    public List<PartnerBookingView> partnerBookings(String subject, String status) {
        if (status != null && !STATUSES.contains(status)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Request validation failed");
        }
        var m = repo.membershipOf(subject).orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN, "not_a_partner", "No partner account is linked"));
        if (!com.zangar.homeservices.security.PartnerAccess.allows(m.role(), com.zangar.homeservices.security.Permission.BOOKINGS_READ)) {
            throw new ApiException(HttpStatus.FORBIDDEN, "insufficient_role", "Your role does not allow this");
        }
        UUID partner = m.partnerId();
        expireDue(partner, null);
        var all = repo.partnerBookings(partner, status);
        if (com.zangar.homeservices.security.PartnerAccess.allows(m.role(), com.zangar.homeservices.security.Permission.BOOKINGS_READ_ALL)) return all;
        // ADR 015: STAFF sees only the bookings assigned to the specialist their account is linked to (none if unlinked)
        UUID own = repo.memberSpecialist(subject).orElse(null);
        return own == null ? List.of() : all.stream().filter(b -> own.equals(b.specialistId())).toList();
    }

    @Transactional(readOnly = true, isolation = org.springframework.transaction.annotation.Isolation.REPEATABLE_READ)
    public TeamStatsView teamStats(String subject, String from, String to) {
        UUID company = partner(subject, com.zangar.homeservices.security.Permission.BOOKINGS_READ_ALL);
        if (from != null && to != null && from.matches("[0-9]{4}-[0-9]{2}-[0-9]{2}") && to.matches("[0-9]{4}-[0-9]{2}-[0-9]{2}")) {
            try {
                LocalDate start = LocalDate.parse(from);
                LocalDate end = LocalDate.parse(to);
                if (start.getYear() > 0 && !end.isBefore(start) && end.isBefore(start.plusDays(366))) {
                    return repo.teamStats(company, start, end.plusDays(1));
                }
            } catch (java.time.format.DateTimeParseException ignored) {
                // Invalid calendar date uses the same public range error.
            }
        }
        throw new ApiException(HttpStatus.BAD_REQUEST, "invalid_period", "Select 1 to 366 days inclusive");
    }

    /** Aggregates of one own specialist; another tenant's specialist is indistinguishable from a missing one. */
    public SpecialistStatsView specialistStats(String subject, UUID specialistId) {
        return repo.specialistStats(partner(subject, com.zangar.homeservices.security.Permission.BOOKINGS_READ_ALL), specialistId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "specialist_not_found", "Specialist not found"));
    }

    /** Order counters of one own service; another tenant's service is indistinguishable from a missing one. */
    public ServiceStatsView serviceStats(String subject, UUID offerId) {
        return repo.serviceStats(partner(subject, com.zangar.homeservices.security.Permission.BOOKINGS_READ_ALL), offerId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found"));
    }

    /** The caller's own company profile; the tenant is the membership-resolved partner, never request input. */
    public PartnerProfileView partnerProfile(String subject) {
        return repo.partnerProfile(partner(subject)).orElseThrow(BookingService::notFound);
    }

    /** Replaces the editable company profile fields. Legal identity (official name, registration, sector) is never accepted here. */
    @Transactional
    public PartnerProfileView updatePartnerProfile(String subject, PartnerProfileInput body) {
        UUID partner = partner(subject, com.zangar.homeservices.security.Permission.PROFILE_WRITE);
        if (!repo.cityActive(body.city())) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_city", "This city is unavailable");
        }
        repo.updatePartnerProfile(partner, body);
        return repo.partnerProfile(partner).orElseThrow(BookingService::notFound);
    }

    /** Partner-scoped history of one booking; another tenant's booking is indistinguishable from a missing one. */
    @Transactional
    public List<PartnerEventView> partnerTimeline(String subject, UUID id) {
        readableBooking(subject, id);
        expireIfDue(id);
        return repo.partnerTimeline(id);
    }

    private static final Set<String> DISPUTE_STATUSES = Set.of("open", "resolved", "rejected", "cancelled");

    /** All disputes of the caller's partner bookings; an unknown status filter is a 400, never silently ignored. */
    public List<PartnerDisputeView> partnerDisputesAll(String subject, String status) {
        if (status != null && !DISPUTE_STATUSES.contains(status)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Request validation failed");
        }
        return repo.partnerDisputesAll(partner(subject, com.zangar.homeservices.security.Permission.DISPUTES_READ), status);
    }

    @Transactional
    public PartnerBookingView decide(String subject, UUID id, boolean confirm) {
        return decide(subject, id, confirm, null);
    }

    @Transactional
    public PartnerBookingView decide(String subject, UUID id, boolean confirm, DeclineRequest decline) {
        UUID partner = partner(subject, com.zangar.homeservices.security.Permission.BOOKINGS_WRITE);
        repo.partnerBooking(partner, id).orElseThrow(BookingService::notFound);
        if (expireIfDue(id)) {
            throw new ApiException(HttpStatus.CONFLICT, "decision_deadline_expired", "The decision window has expired");
        }
        // The decline reason/comment (B3) rides on the audit event detail: "reason" or "reason: comment".
        // Length is bounded by the DTO (reason ≤14 + comment ≤240 < the 300-char detail check).
        String detail = null;
        if (!confirm && decline != null) {
            String reason = decline.reason() == null ? null : decline.reason().strip();
            String comment = decline.comment() == null || decline.comment().isBlank() ? null : decline.comment().strip();
            if (reason != null || comment != null) {
                detail = (reason == null ? "" : reason) + (comment == null ? "" : (reason == null ? "" : ": ") + comment);
            }
        }
        move(BookingRepository.Scope.ofPartner(partner), id, "business", subject, confirm ? "confirm" : "decline", Set.of("pending"),
                confirm ? "confirmed" : "declined", BookingRepository.KEEP, "Only a pending request can be decided", detail);
        return repo.partnerBooking(partner, id).orElseThrow();
    }

    /** Assigns (or replaces) the specialist. A specialist of another partner is indistinguishable from a missing one. */
    @Transactional
    public PartnerBookingView assign(String subject, UUID id, UUID specialistId) {
        UUID partner = partner(subject, com.zangar.homeservices.security.Permission.BOOKINGS_WRITE);
        if (!repo.activeSpecialistOf(partner, specialistId)) {
            throw new ApiException(HttpStatus.NOT_FOUND, "specialist_not_found", "Specialist not found");
        }
        // Personal weekly hours gate assignment only (the slot grid stays bookable by anyone);
        // an out-of-schedule specialist is refused before any transition is attempted.
        PartnerBookingView current = repo.partnerBooking(partner, id).orElse(null);
        if (current != null) {
            int slotMinutes = current.slotMinutes();
            if (!repo.specialistWithinSchedule(specialistId, OffsetDateTime.parse(current.slot()), slotMinutes)) {
                throw new ApiException(HttpStatus.CONFLICT, "specialist_not_available", "The specialist does not work at this time");
            }
        }
        try {
            move(BookingRepository.Scope.ofPartner(partner), id, "business", subject, "assign", Set.of("confirmed", "assigned", "accepted"),
                    "assigned", specialistId, "Only a confirmed or assigned request can be assigned", repo.specialistName(specialistId).map(OrdersService::publicName).orElse(null));
        } catch (DuplicateKeyException e) {
            throw new ApiException(HttpStatus.CONFLICT, "specialist_busy", "The specialist already has a job at this time");
        }
        return repo.partnerBooking(partner, id).orElseThrow();
    }

    /**
     * B2: asks the call provider to connect this partner with the booking's customer. No phone number
     * crosses this API in either direction. A still-valid session for the same booking is reused.
     */
    @Transactional
    public CallSessionView requestCall(String subject, UUID id) {
        UUID partner = partner(subject, com.zangar.homeservices.security.Permission.BOOKINGS_WRITE);
        PartnerBookingView view = repo.partnerBooking(partner, id).orElseThrow(BookingService::notFound);
        return openCallSession(partner, id, subject, view.customerName());
    }

    /** B2 from the specialist side: same mediated session, scoped to the specialist's own job. */
    @Transactional
    public CallSessionView requestProCall(String subject, UUID id) {
        UUID specialistId = specialist(subject);
        ProJobView view = repo.proJob(specialistId, id).orElseThrow(BookingService::notFound);
        UUID partner = repo.partnerOfSpecialist(specialistId);
        return openCallSession(partner, id, subject, view.customerName());
    }

    private CallSessionView openCallSession(UUID partner, UUID id, String initiatedBy, String customerName) {
        Instant now = clock.instant();
        var active = repo.activeCallSession(partner, id, now);
        if (active.isPresent()) {
            var s = active.get();
            return new CallSessionView(s.id(), s.bookingId(), customerName, s.status(), s.provider(),
                    BookingRepository.iso(s.expiresAt()));
        }
        Instant expires = now.plus(Duration.ofMinutes(10));
        UUID sessionId = repo.insertCallSession(id, partner, initiatedBy, calls.mode(), expires);
        return new CallSessionView(sessionId, id, customerName, "requested", calls.mode(),
                BookingRepository.iso(expires.atOffset(java.time.ZoneOffset.UTC)));
    }

    @Transactional
    public PartnerBookingView partnerCancel(String subject, UUID id, String category) {
        UUID partner = partner(subject, com.zangar.homeservices.security.Permission.BOOKINGS_WRITE);
        var scope = BookingRepository.Scope.ofPartner(partner);
        repo.statusOf(scope, id).orElseThrow(BookingService::notFound);
        expireIfDue(id);
        move(scope, id, "business", subject, "cancel", BUSINESS_CANCEL, "cancelled",
                BookingRepository.KEEP, "The request can no longer be cancelled");
        String resolved = cancelCategory(category, null);
        if (resolved != null) repo.setCancelReasonCategory(id, resolved);
        return repo.partnerBooking(partner, id).orElseThrow();
    }

    @Transactional
    public PartnerBookingView partnerReschedule(String subject, UUID id, OffsetDateTime slot) {
        UUID partner = partner(subject, com.zangar.homeservices.security.Permission.BOOKINGS_WRITE);
        rescheduleTo(BookingRepository.Scope.ofPartner(partner), id, "business", subject, slot);
        return repo.partnerBooking(partner, id).orElseThrow();
    }

    public List<SpecialistView> specialists(String subject) { return repo.specialistsOf(partner(subject, com.zangar.homeservices.security.Permission.SCHEDULE_READ)); }

    private static String blankToNull(String value) {
        return value == null || value.isBlank() ? null : value.strip();
    }

    @Transactional
    public SpecialistView partnerCreateSpecialist(String subject, PartnerCreateSpecialist req) {
        UUID partner = partner(subject, com.zangar.homeservices.security.Permission.SCHEDULE_WRITE);
        UUID id = repo.createSpecialist(partner, req.name().strip(), null,
                blankToNull(req.phone()), blankToNull(req.specialtyRu()), blankToNull(req.specialtyKk()),
                blankToNull(req.specialtyEn()), req.experienceYears());
        return new SpecialistView(id, req.name().strip(), false, true, true,
                blankToNull(req.phone()), blankToNull(req.specialtyRu()), blankToNull(req.specialtyKk()),
                blankToNull(req.specialtyEn()), req.experienceYears(), null, false, false);
    }

    /** B13 invite validity: a week to confirm the number in ZANGAR Pro. */
    static final Duration INVITE_WINDOW = Duration.ofDays(7);

    /**
     * Invites a master by phone (B13): creates the unlinked, off-shift specialist row with a pending
     * invite and hands delivery to the invite seam (mock on DEV/TEST). The master confirms possession
     * of the number through the Keycloak phone OTP in Pro; acceptance auto-links (see acceptInvite).
     * The same phone already present at this partner is a conflict, whatever its link state.
     */
    @Transactional
    public SpecialistView inviteSpecialist(String subject, InviteSpecialist req) {
        UUID partner = partner(subject, com.zangar.homeservices.security.Permission.SCHEDULE_WRITE);
        String phone = req.phone().strip();
        if (repo.specialistWithPhone(partner, phone).isPresent()) {
            throw new ApiException(HttpStatus.CONFLICT, "specialist_already_exists", "A specialist with this phone already exists");
        }
        Instant now = clock.instant();
        UUID id = repo.createInvitedSpecialist(partner, req.name().strip(), phone,
                blankToNull(req.specialtyRu()), blankToNull(req.specialtyKk()), blankToNull(req.specialtyEn()),
                req.experienceYears(), now.plus(INVITE_WINDOW), now, invites.mode());
        invites.invited(id, partner);
        return repo.specialistOf(partner, id).orElseThrow(BookingService::notFound);
    }

    /** Re-sends an outstanding invite: refreshes expiry and delivery stamp. Linked rows are refused. */
    @Transactional
    public SpecialistView resendInvite(String subject, UUID id) {
        UUID partner = partner(subject, com.zangar.homeservices.security.Permission.SCHEDULE_WRITE);
        SpecialistView current = repo.specialistOf(partner, id)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "specialist_not_found", "Specialist not found"));
        if (current.linked()) {
            throw new ApiException(HttpStatus.CONFLICT, "already_linked", "The specialist account is already linked");
        }
        if (!current.active()) {
            throw new ApiException(HttpStatus.CONFLICT, "specialist_deactivated", "The specialist was deactivated by the company");
        }
        Instant now = clock.instant();
        repo.refreshInvite(id, now.plus(INVITE_WINDOW), now, invites.mode());
        invites.invited(id, partner);
        return repo.specialistOf(partner, id).orElseThrow(BookingService::notFound);
    }

    /**
     * B13 acceptance, called by the Pro app right after sign-in: the token subject's verified phone
     * (read from Identity, never from the request) auto-links the single outstanding invite for that
     * number. Already-linked subjects get their profile back idempotently; deactivation loses only
     * this company's access — the Pro account itself keeps working.
     */
    @Transactional
    public ProMeView acceptInvite(String subject) {
        if (repo.specialistViewOfSubject(subject).isPresent()) {
            return proMe(subject);
        }
        String phone = identities.verifiedPhone(subject)
                .orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN, "invite_phone_not_verified", "No verified phone on this account"));
        var pending = repo.pendingInvitesForPhone(phone, clock.instant());
        if (pending.isEmpty()) {
            throw new ApiException(HttpStatus.NOT_FOUND, "invite_not_found", "No invitation for this phone number");
        }
        if (pending.size() > 1) {
            throw new ApiException(HttpStatus.CONFLICT, "invite_conflict", "Several invitations match this phone number");
        }
        if (repo.linkInvitedSpecialist(pending.get(0).id(), subject).isEmpty()) {
            throw new ApiException(HttpStatus.CONFLICT, "already_linked", "The invitation was already claimed");
        }
        return proMe(subject);
    }

    @Transactional
    public SpecialistView updateSpecialist(String subject, UUID id, UpdateSpecialist req) {
        UUID partner = partner(subject, com.zangar.homeservices.security.Permission.SCHEDULE_WRITE);
        SpecialistView current = repo.specialistOf(partner, id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "specialist_not_found", "Specialist not found"));
        if (current.active() && !req.active() && repo.liveJobsOf(id) > 0) {
            throw new ApiException(HttpStatus.CONFLICT, "has_live_jobs", "Reassign the specialist's current jobs first");
        }
        repo.updateSpecialist(partner, id, req.name().strip(), req.active(), req.available(),
                blankToNull(req.phone()), blankToNull(req.specialtyRu()), blankToNull(req.specialtyKk()),
                blankToNull(req.specialtyEn()), req.experienceYears());
        return repo.specialistOf(partner, id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "specialist_not_found", "Specialist not found"));
    }

    public Schedule schedule(String subject) { return new Schedule(repo.schedule(partner(subject, com.zangar.homeservices.security.Permission.SCHEDULE_READ))); }

    private static void validateScheduleDays(List<ScheduleDay> days) {
        java.util.Set<Integer> seen = new java.util.HashSet<>();
        for (ScheduleDay d : days) {
            if (!seen.add(d.weekday())) throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_schedule", "A weekday may appear once");
            if (!LocalTime.parse(d.end()).isAfter(LocalTime.parse(d.start()))) {
                throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_schedule", "The end must be after the start");
            }
        }
    }

    @Transactional
    public Schedule replaceSchedule(String subject, Schedule req) {
        UUID partner = partner(subject, com.zangar.homeservices.security.Permission.SCHEDULE_WRITE);
        validateScheduleDays(req.days());
        repo.replaceSchedule(partner, req.days().stream().sorted(java.util.Comparator.comparing(ScheduleDay::weekday)).toList());
        return new Schedule(repo.schedule(partner));
    }

    /** Weekly hours of one own specialist; empty means no personal restriction. Another tenant's specialist is a 404. */
    public Schedule specialistSchedule(String subject, UUID specialistId) {
        UUID partner = partner(subject, com.zangar.homeservices.security.Permission.SCHEDULE_READ);
        repo.specialistOf(partner, specialistId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "specialist_not_found", "Specialist not found"));
        return new Schedule(repo.specialistSchedule(specialistId));
    }

    @Transactional
    public Schedule replaceSpecialistSchedule(String subject, UUID specialistId, Schedule req) {
        UUID partner = partner(subject, com.zangar.homeservices.security.Permission.SCHEDULE_WRITE);
        repo.specialistOf(partner, specialistId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "specialist_not_found", "Specialist not found"));
        validateScheduleDays(req.days());
        repo.replaceSpecialistSchedule(specialistId, req.days().stream().sorted(java.util.Comparator.comparing(ScheduleDay::weekday)).toList());
        return new Schedule(repo.specialistSchedule(specialistId));
    }

    // ---- pro (specialist; scope = the specialist row linked to the token subject) ----------------------------------

    private UUID specialist(String subject) {
        SpecialistView linked = repo.specialistViewOfSubject(subject)
                .orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN, "not_a_specialist", "No specialist account is linked"));
        if (!linked.active()) {
            throw new ApiException(HttpStatus.FORBIDDEN, "specialist_deactivated", "The specialist account was deactivated by the company");
        }
        if (linked.restricted()) {
            throw new ApiException(HttpStatus.FORBIDDEN, "account_restricted", "The specialist account is temporarily restricted");
        }
        return linked.id();
    }

    public List<ProJobView> proJobs(String subject) { return repo.proJobs(specialist(subject)); }

    /** The calling specialist's profile: company name and rating are resolved server-side, never client-chosen. */
    public ProMeView proMe(String subject) {
        SpecialistView me = repo.specialistViewOfSubject(subject)
                .orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN, "not_a_specialist", "No specialist account is linked"));
        if (!me.active()) {
            throw new ApiException(HttpStatus.FORBIDDEN, "specialist_deactivated", "The specialist account was deactivated by the company");
        }
        if (me.restricted()) {
            throw new ApiException(HttpStatus.FORBIDDEN, "account_restricted", "The specialist account is temporarily restricted");
        }
        var stats = repo.ratingStatsOf(me.id());
        return new ProMeView(me.id(), me.name(), repo.partnerNameOfSpecialist(me.id()), me.active(), me.available(),
                stats.publishedAvg(), stats.publishedReviews(), stats.totalReviews(), repo.completedJobsOf(me.id()),
                me.specialtyRu(), me.specialtyKk(), me.specialtyEn(), me.verified(), me.experienceYears());
    }

    @Transactional
    public ProMeView setProAvailability(String subject, AvailabilityInput req) {
        UUID sp = specialist(subject);
        repo.setSpecialistAvailable(sp, req.available());
        return proMe(subject);
    }

    public List<ProReviewView> proReviews(String subject) { return repo.proReviews(specialist(subject)); }

    /** The employing partner's working schedule, read-only for the specialist (the company owns it). */
    public Schedule proSchedule(String subject) {
        return new Schedule(repo.schedule(repo.partnerOfSpecialist(specialist(subject))));
    }

    public List<ProDisputeView> proDisputes(String subject) { return repo.proDisputesOf(specialist(subject)); }

    /** Specialist declines an assignment (ref 23): the reason/comment rides on the audit event
     * detail exactly like the partner decline (B3): "reason" or "reason: comment". */
    @Transactional
    public ProJobView proDecline(String subject, UUID id, ProDeclineRequest in) {
        String detail = null;
        if (in != null) {
            String reason = in.reason() == null ? null : in.reason().strip();
            String comment = in.comment() == null || in.comment().isBlank() ? null : in.comment().strip();
            if (reason != null || comment != null) {
                detail = (reason == null ? "" : reason) + (comment == null ? "" : (reason == null ? "" : ": ") + comment);
            }
        }
        return proAct(subject, id, "decline", detail);
    }

    /** accept | decline | depart | arrive | start | complete. Unknown actions never reach here (fixed routes). */
    @Transactional
    public ProJobView proAct(String subject, UUID id, String action) {
        return proAct(subject, id, action, null);
    }

    private ProJobView proAct(String subject, UUID id, String action, String declineDetail) {
        UUID sp = specialist(subject);
        var scope = BookingRepository.Scope.ofSpecialist(sp);
        switch (action) {
            case "accept" -> move(scope, id, "pro", subject, action, Set.of("assigned"), "accepted", BookingRepository.KEEP, "The job cannot be accepted now");
            case "depart" -> move(scope, id, "pro", subject, action, Set.of("accepted"), "en_route", BookingRepository.KEEP, "Accept the job first");
            case "arrive" -> move(scope, id, "pro", subject, action, Set.of("en_route"), "arrived", BookingRepository.KEEP, "Start the trip first");
            case "start" -> move(scope, id, "pro", subject, action, Set.of("arrived"), "in_progress", BookingRepository.KEEP, "Arrive first");
            case "complete" -> {
                repo.lockBooking(id);
                if (repo.proJob(sp, id).isPresent() && repo.hasOpenEstimate(id)) {
                    throw new ApiException(HttpStatus.CONFLICT, "estimate_pending", "The customer has not decided on the proposed price yet");
                }
                move(scope, id, "pro", subject, action, Set.of("in_progress"), "completed", BookingRepository.KEEP, "The work has not started");
            }
            case "decline" -> {
                ProJobView before = repo.proJob(sp, id).orElseThrow(BookingService::notFound);
                move(scope, id, "pro", subject, action, Set.of("assigned", "accepted"), "confirmed", BookingRepository.CLEAR, "The job can no longer be declined", declineDetail);
                // the job left this specialist: report what it became for them, not a lookup that is now out of scope
                return new ProJobView(before.id(), "declined", before.serviceTitle(), before.slot(), before.street(), before.apartment(), before.note(), before.version() + 1,
                        before.orderNumber(), before.urgent(), before.materialsNeeded(), before.problemPhotoCount(), before.latitude(), before.longitude(), before.cancelReasonCategory(), before.customerName(), before.slotEnd(), before.startedAt(), before.acceptedAt(), before.enRouteAt(), before.arrivedAt());
            }
            default -> throw new IllegalArgumentException(action);
        }
        return repo.proJob(sp, id).orElseThrow();
    }

    @Transactional
    public ServiceView createOffer(String subject, CreateOffer req) {
        UUID partner = partner(subject, com.zangar.homeservices.security.Permission.OFFERS_WRITE);
        LocalTime ws = req.workStart() == null ? LocalTime.of(9, 0) : req.workStart();
        LocalTime we = req.workEnd() == null ? LocalTime.of(20, 0) : req.workEnd();
        int slot = req.slotMinutes() == null ? 60 : req.slotMinutes();
        if (!we.isAfter(ws) || Duration.between(ws, we).toMinutes() < slot) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_hours", "Working hours must fit at least one slot");
        }
        checkCategory(req.categoryId());
        return service(repo.createOffer(partner, req));
    }

    private void checkCategory(UUID categoryId) {
        if (categoryId != null && !repo.categoryActive(categoryId)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_category", "Unknown or inactive category");
        }
    }

    public List<CategoryView> categories() { return repo.categories(true); }

    /** Idempotent. Only the owning partner can deactivate; another tenant's offer is indistinguishable from a missing one. */
    @Transactional
    public ServiceView deactivateOffer(String subject, UUID id) {
        UUID partner = partner(subject, com.zangar.homeservices.security.Permission.OFFERS_WRITE);
        repo.deactivateOffer(partner, id);
        return repo.offerOf(partner, id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found"));
    }

    /** The partner edits its own offer. Price, texts and the master change freely; working hours and the slot length only while no future request holds a slot. */
    @Transactional
    public ServiceView updateOffer(String subject, UUID id, UpdateOffer req) {
        UUID partner = partner(subject, com.zangar.homeservices.security.Permission.OFFERS_WRITE);
        ServiceView current = repo.offerOf(partner, id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found"));
        LocalTime ws = req.workStart() == null ? LocalTime.of(9, 0) : req.workStart();
        LocalTime we = req.workEnd() == null ? LocalTime.of(20, 0) : req.workEnd();
        int slot = req.slotMinutes() == null ? 60 : req.slotMinutes();
        if (!we.isAfter(ws) || Duration.between(ws, we).toMinutes() < slot) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_hours", "Working hours must fit at least one slot");
        }
        boolean scheduleChanged = !ws.equals(LocalTime.parse(current.hours().start())) || !we.equals(LocalTime.parse(current.hours().end())) || slot != current.slotMinutes();
        if (scheduleChanged && repo.openFutureBookings(id) > 0) {
            throw new ApiException(HttpStatus.CONFLICT, "schedule_locked", "Working hours cannot change while future requests hold slots");
        }
        checkCategory(req.categoryId());
        repo.updateOffer(partner, id, req, ws, we, slot);
        return repo.offerOf(partner, id).orElseThrow();
    }

    /** Idempotent counterpart of deactivate. */
    @Transactional
    public ServiceView activateOffer(String subject, UUID id) {
        UUID partner = partner(subject, com.zangar.homeservices.security.Permission.OFFERS_WRITE);
        repo.activateOffer(partner, id);
        return repo.offerOf(partner, id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found"));
    }

    public List<ServiceView> partnerOffers(String subject) { return repo.offersOf(partner(subject, com.zangar.homeservices.security.Permission.OFFERS_READ)); }

    // ---- control ---------------------------------------------------------------------------------------------

    @Transactional
    public PartnerView createPartner(CreatePartner req) {
        try {
            return new PartnerView(repo.createPartner(req.name().strip(), req.memberSubject().strip()), req.name().strip());
        } catch (DuplicateKeyException e) {
            throw new ApiException(HttpStatus.CONFLICT, "already_linked", "The subject already belongs to a partner");
        }
    }

    @Transactional
    public SpecialistView createSpecialist(UUID partnerId, CreateSpecialist req) {
        if (!repo.partnerExists(partnerId)) throw new ApiException(HttpStatus.NOT_FOUND, "partner_not_found", "Partner not found");
        String sub = req.memberSubject() == null || req.memberSubject().isBlank() ? null : req.memberSubject().strip();
        try {
            UUID id = repo.createSpecialist(partnerId, req.name().strip(), sub);
            return new SpecialistView(id, req.name().strip(), sub != null, true, true, null, null, null, null, null, null, false, false);
        } catch (DuplicateKeyException e) {
            throw new ApiException(HttpStatus.CONFLICT, "already_linked", "The subject already belongs to a specialist");
        }
    }


    public List<ControlPartnerView> controlPartners() { return repo.controlPartners(); }

    public List<SpecialistView> controlSpecialists(UUID partnerId) {
        if (!repo.partnerExists(partnerId)) throw new ApiException(HttpStatus.NOT_FOUND, "partner_not_found", "Partner not found");
        return repo.specialistsOf(partnerId);
    }

    @Transactional
    public SpecialistView linkSpecialist(UUID partnerId, UUID id, LinkSpecialist req) {
        String subject = req.memberSubject().strip();
        try {
            var linked = repo.linkSpecialist(partnerId, id, subject);
            if (linked.isPresent()) return linked.get();
            var existing = repo.specialistLinkedTo(partnerId, id, subject);
            if (existing.isPresent()) return existing.get();
        } catch (DuplicateKeyException e) {
            throw new ApiException(HttpStatus.CONFLICT, "already_linked", "The subject already belongs to a specialist");
        }
        repo.specialistOf(partnerId, id).orElseThrow(() ->
                new ApiException(HttpStatus.NOT_FOUND, "specialist_not_found", "Specialist not found"));
        throw new ApiException(HttpStatus.CONFLICT, "specialist_already_linked", "The specialist already has an account");
    }

    public ControlOrderPage orderHistory(UUID partnerId, UUID specialistId, String status, String q, int offset, int limit) {
        if ((partnerId == null) == (specialistId == null) || offset < 0 || limit < 1 || limit > 100
                || q.length() > 128 || q.indexOf(0) >= 0 || (status != null && !STATUSES.contains(status))) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_history_filter", "Invalid order history filter");
        }
        var rows = repo.orderHistory(status, specialistId, partnerId, q.strip(), offset, limit + 1);
        return new ControlOrderPage(rows.stream().limit(limit).toList(), rows.size() > limit);
    }

    public List<ControlOrderView> controlOrders(String status, UUID specialistId) {
        if (status != null && !STATUSES.contains(status)) throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_status", "Unknown status");
        return repo.controlOrders(status, specialistId, 200);
    }

    public List<CategoryView> controlCategories() { return repo.categories(false); }

    @Transactional
    public CategoryView createCategory(CategoryInput in) {
        UUID id = repo.createCategory(in);
        return repo.categories(false).stream().filter(c -> c.id().equals(id)).findFirst().orElseThrow();
    }

    @Transactional
    public CategoryView updateCategory(UUID id, CategoryInput in) {
        if (!repo.updateCategory(id, in)) throw new ApiException(HttpStatus.NOT_FOUND, "category_not_found", "Category not found");
        return repo.categories(false).stream().filter(c -> c.id().equals(id)).findFirst().orElseThrow();
    }

    public List<ControlServiceView> controlServices() { return repo.controlServices(); }

    @Transactional
    public List<ControlServiceView> setServiceActive(UUID id, boolean active) {
        if (!repo.setOfferActive(id, active)) throw new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found");
        return repo.controlServices();
    }

    @Transactional(readOnly = true, isolation = org.springframework.transaction.annotation.Isolation.REPEATABLE_READ)
    public PerformanceReport performance(UUID specialistId, UUID partnerId) {
        if ((specialistId == null) == (partnerId == null)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_performance_scope", "Specify one specialist or partner");
        }
        if (specialistId != null ? !repo.specialistExists(specialistId) : !repo.partnerExists(partnerId)) {
            throw new ApiException(HttpStatus.NOT_FOUND, "performance_subject_not_found", "Specialist or partner not found");
        }
        return repo.performance(specialistId, partnerId, clock.instant());
    }

    public DashboardSummary dashboard() { return repo.dashboard(clock.instant()); }

    public ControlClientPage clientPage(String q, String activity, String sort, int limit, int offset) {
        if (q.length() > 128 || q.indexOf(0) >= 0 || limit < 1 || limit > 100 || offset < 0
                || !Set.of("all", "active", "inactive", "recent").contains(activity)
                || !Set.of("last", "first", "orders", "name").contains(sort)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_client_filter", "Invalid client filter");
        }
        return repo.clientPage(q.strip(), activity, sort, limit, offset);
    }

    public List<ControlClientView> controlClients() { return repo.controlClients(); }

    public List<ControlSpecialistView> controlSpecialists() { return repo.controlSpecialists(); }

    /** Read-only weekly schedule of one specialist for Control (slot 035); empty = no personal restriction. */
    public Schedule controlSpecialistSchedule(UUID specialistId) {
        if (!repo.specialistExists(specialistId)) {
            throw new ApiException(HttpStatus.NOT_FOUND, "specialist_not_found", "Specialist not found");
        }
        return new Schedule(repo.specialistSchedule(specialistId));
    }

    public List<AuditEntry> audit(UUID bookingId) {
        if (!repo.bookingExists(bookingId)) throw notFound();
        return repo.audit(bookingId);
    }

    // ---- estimates and extra work (price approval) -------------------------------------------------------------------

    static final Set<String> ESTIMATE_STATUSES = Set.of("arrived", "in_progress");

    public List<EstimateView> proEstimates(String subject, UUID id) {
        repo.proJob(specialist(subject), id).orElseThrow(BookingService::notFound);
        return repo.estimates(id);
    }

    /** The specialist on site proposes a price (estimate) or additional work (extra). The customer must approve before completion.
     *  With line items the server recomputes the total: the announced amount must equal the sum of qty * unit price. */
    @Transactional
    public EstimateView propose(String subject, UUID id, ProposeEstimate req) {
        UUID sp = specialist(subject);
        repo.lockBooking(id);
        ProJobView job = repo.proJob(sp, id).orElseThrow(BookingService::notFound);
        if (!ESTIMATE_STATUSES.contains(job.status())) {
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "A price can be proposed only after arrival and before completion");
        }
        var lines = req.lines() == null ? List.<EstimateLineInput>of() : req.lines();
        if (!lines.isEmpty()) {
            long sum = lines.stream().mapToLong(l -> (long) l.qty() * l.unitPriceTenge()).sum();
            if (sum > 10_000_000L) {
                throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_estimate", "The estimate total exceeds the limit");
            }
            if (sum != req.amountTenge()) {
                throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "estimate_amount_mismatch", "The amount must equal the sum of the line items");
            }
        }
        UUID eid = UUID.randomUUID();
        try {
            repo.insertEstimate(eid, id, req.kind(), req.title().strip(), req.amountTenge(), req.note(), sp);
        } catch (DuplicateKeyException e) {
            throw new ApiException(HttpStatus.CONFLICT, "estimate_pending", "A proposed price is already waiting for the customer");
        }
        if (!lines.isEmpty()) repo.insertEstimateLines(eid, lines);
        repo.addEvent(id, "pro", subject, "estimate_proposed", job.status(), job.status(), req.kind() + " " + req.amountTenge());
        return repo.estimates(id).stream().filter(x -> x.id().equals(eid)).findFirst().orElseThrow();
    }

    @Transactional
    public EstimateView withdraw(String subject, UUID id, UUID estimateId) {
        UUID sp = specialist(subject);
        ProJobView job = repo.proJob(sp, id).orElseThrow(BookingService::notFound);
        if (!repo.withdrawEstimate(sp, id, estimateId)) {
            throw estimateConflict(id, estimateId);
        }
        repo.addEvent(id, "pro", subject, "estimate_withdrawn", job.status(), job.status(), null);
        return repo.estimates(id).stream().filter(x -> x.id().equals(estimateId)).findFirst().orElseThrow();
    }

    public List<EstimateView> consumerEstimates(String consumer, UUID id) {
        repo.consumerBooking(consumer, id).orElseThrow(BookingService::notFound);
        return repo.estimates(id);
    }

    @Transactional
    public EstimateView decideEstimate(String consumer, UUID id, UUID estimateId, boolean approve) {
        BookingView b = repo.consumerBooking(consumer, id).orElseThrow(BookingService::notFound);
        if (!repo.decideEstimate(consumer, id, estimateId, approve ? "approved" : "rejected")) {
            throw estimateConflict(id, estimateId);
        }
        repo.addEvent(id, "consumer", consumer, approve ? "estimate_approved" : "estimate_rejected", b.status(), b.status(), null);
        return repo.estimates(id).stream().filter(x -> x.id().equals(estimateId)).findFirst().orElseThrow();
    }

    public List<EstimateView> partnerEstimates(String subject, UUID id) {
        readableBooking(subject, id);
        return repo.estimates(id);
    }

    /** Control read of a booking's estimates (all tenants); estimate lines carry no consumer identity. */
    public List<EstimateView> controlEstimates(UUID id) {
        if (!repo.bookingExists(id)) throw notFound();
        return repo.estimates(id);
    }

    private ApiException estimateConflict(UUID booking, UUID estimate) {
        return repo.estimateOpen(booking, estimate)
                ? new ApiException(HttpStatus.CONFLICT, "invalid_state", "The price was already decided or withdrawn")
                : new ApiException(HttpStatus.NOT_FOUND, "estimate_not_found", "Estimate not found");
    }

    // ---- photo evidence (storage behind PhotoStorage; refused honestly when no provider is configured) --------------

    static final int MAX_PHOTOS_PER_JOB = 20;
    static final Set<String> PHOTO_STATUSES = Set.of("arrived", "in_progress");

    /** Reserves a photo slot and returns the upload URL. The server picks the storage key; the client never chooses a path. */
    @Transactional
    public PhotoUpload requestPhoto(String subject, UUID id, RequestPhoto req) {
        UUID sp = specialist(subject);
        repo.lockBooking(id);
        ProJobView job = repo.proJob(sp, id).orElseThrow(BookingService::notFound);
        if (!PHOTO_STATUSES.contains(job.status())) {
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "Photos can be added after arrival and before completion");
        }
        if (repo.photoCount(id) >= MAX_PHOTOS_PER_JOB) {
            throw new ApiException(HttpStatus.CONFLICT, "photo_limit", "Too many photos for this job");
        }
        UUID pid = UUID.randomUUID();
        String key = "bookings/" + id + "/" + pid;
        PhotoStorage.UploadTarget target = storage.prepareUpload(key, req.contentType(), req.sizeBytes()); // 503 when not configured: nothing stored
        repo.insertPhoto(pid, id, req.kind(), req.contentType(), req.sizeBytes(), key, sp);
        repo.addEvent(id, "pro", subject, "photo_requested", job.status(), job.status(), req.kind());
        return new PhotoUpload(repo.photo(pid), target.url(), target.expiresAt().toString());
    }

    /** Marks the photo uploaded only after the storage confirms the object exists with the announced size. */
    @Transactional
    public PhotoView confirmPhoto(String subject, UUID id, UUID photoId) {
        UUID sp = specialist(subject);
        ProJobView job = repo.proJob(sp, id).orElseThrow(BookingService::notFound);
        String[] meta = repo.photoKey(id, photoId, sp).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "photo_not_found", "Photo not found"));
        if (repo.photoReservationExpired(photoId)) {
            throw new ApiException(HttpStatus.CONFLICT, "photo_expired", "The upload window has closed; request a new photo");
        }
        if (!storage.confirmUpload(meta[0], meta[2], Long.parseLong(meta[1]))) {
            throw new ApiException(HttpStatus.CONFLICT, "not_uploaded", "The file has not reached storage yet");
        }
        if (repo.markUploaded(photoId)) {
            repo.addEvent(id, "pro", subject, "photo_uploaded", job.status(), job.status(), null);
        }
        return repo.photo(photoId);
    }

    private PhotoViewUrl photoUrl(UUID id, UUID photoId) {
        String key = repo.uploadedPhotoKey(id, photoId).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "photo_not_found", "Photo not found"));
        PhotoStorage.UploadTarget t = storage.viewUrl(key);
        return new PhotoViewUrl(t.url(), t.expiresAt().toString());
    }

    public PhotoViewUrl proPhotoUrl(String subject, UUID id, UUID photoId) {
        repo.proJob(specialist(subject), id).orElseThrow(BookingService::notFound);
        return photoUrl(id, photoId);
    }

    public PhotoViewUrl consumerPhotoUrl(String consumer, UUID id, UUID photoId) {
        repo.consumerBooking(consumer, id).orElseThrow(BookingService::notFound);
        return photoUrl(id, photoId);
    }

    public PhotoViewUrl partnerPhotoUrl(String subject, UUID id, UUID photoId) {
        readableBooking(subject, id);
        return photoUrl(id, photoId);
    }

    /** Control reviews evidence of any order (disputes). Same private bucket and short-lived URLs as everyone else. */
    public List<PhotoView> controlPhotos(UUID id) {
        repo.offerIdOf(id).orElseThrow(BookingService::notFound);
        return repo.photos(id, true);
    }

    public PhotoViewUrl controlPhotoUrl(UUID id, UUID photoId) {
        repo.offerIdOf(id).orElseThrow(BookingService::notFound);
        return photoUrl(id, photoId);
    }

    public List<PhotoView> proPhotos(String subject, UUID id) {
        repo.proJob(specialist(subject), id).orElseThrow(BookingService::notFound);
        return repo.photos(id, false);
    }

    public List<PhotoView> consumerPhotos(String consumer, UUID id) {
        repo.consumerBooking(consumer, id).orElseThrow(BookingService::notFound);
        return repo.photos(id, true);
    }

    public List<PhotoView> partnerPhotos(String subject, UUID id) {
        readableBooking(subject, id);
        return repo.photos(id, true);
    }

    // ---- reviews and disputes -----------------------------------------------------------------------------------

    public ReviewView partnerReview(String subject, UUID id) {
        readableBooking(subject, id);
        return repo.review(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "review_not_found", "No review yet"));
    }

    /** The customer confirms a completed job. Idempotent; refused while a dispute is open (the report must be decided first). */
    @Transactional
    public CompletionView confirmCompletion(String consumer, UUID id) {
        BookingView b = repo.consumerBooking(consumer, id).orElseThrow(BookingService::notFound);
        if (!"completed".equals(b.status())) {
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "Only a completed job can be confirmed");
        }
        if (repo.hasOpenDispute(id)) {
            throw new ApiException(HttpStatus.CONFLICT, "dispute_open", "Decide the open report first");
        }
        if (repo.insertCompletion(id, consumer)) {
            repo.addEvent(id, "consumer", consumer, "completion_confirmed", b.status(), b.status(), null);
        }
        return repo.completion(id).orElseThrow();
    }

    public CompletionView consumerCompletion(String consumer, UUID id) {
        repo.consumerBooking(consumer, id).orElseThrow(BookingService::notFound);
        return repo.completion(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "completion_not_confirmed", "Not confirmed yet"));
    }

    @Transactional
    public DisputeView openDispute(String consumer, UUID id, OpenDispute req) {
        BookingView b = repo.consumerBooking(consumer, id).orElseThrow(BookingService::notFound);
        if (!"completed".equals(b.status())) {
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "A dispute can be opened for a completed job");
        }
        UUID did = UUID.randomUUID();
        try {
            repo.insertDispute(did, id, consumer, req.reason(), req.description().strip());
        } catch (DuplicateKeyException e) {
            throw new ApiException(HttpStatus.CONFLICT, "dispute_open", "This job already has an open dispute");
        }
        repo.addEvent(id, "consumer", consumer, "dispute_opened", b.status(), b.status(), req.reason());
        return repo.dispute(did).orElseThrow();
    }

    public List<DisputeView> consumerDisputes(String consumer, UUID id) {
        repo.consumerBooking(consumer, id).orElseThrow(BookingService::notFound);
        return repo.disputes(id);
    }

    public List<DisputeView> partnerDisputes(String subject, UUID id) {
        repo.partnerBooking(partner(subject, com.zangar.homeservices.security.Permission.DISPUTES_READ), id).orElseThrow(BookingService::notFound);
        return repo.disputes(id);
    }

    public List<ControlDisputeView> controlDisputes() { return repo.controlDisputes(); }

    @Transactional
    public DisputeView resolveDispute(String actor, UUID disputeId, ResolveDispute req) {
        DisputeView d = repo.dispute(disputeId).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "dispute_not_found", "Dispute not found"));
        if (!repo.resolveDispute(disputeId, req.outcome(), req.resolution().strip(), actor)) {
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "The dispute is already decided");
        }
        repo.addEvent(d.bookingId(), "control", actor, "dispute_" + req.outcome(), "completed", "completed", null);
        return repo.dispute(disputeId).orElseThrow();
    }

    // ---- dispute threads --------------------------------------------------------------------------------------------

    static final int MAX_THREAD_PHOTOS = 5;
    private static final Duration THREAD_PHOTO_TTL = Duration.ofHours(24);

    private DisputeView ownDispute(String consumer, UUID bookingId, UUID disputeId) {
        repo.consumerBooking(consumer, bookingId).orElseThrow(BookingService::notFound);
        return repo.dispute(disputeId).filter(d -> d.bookingId().equals(bookingId))
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "dispute_not_found", "Dispute not found"));
    }

    private DisputeView ownPartnerDispute(String subject, UUID bookingId, UUID disputeId, com.zangar.homeservices.security.Permission permission) {
        repo.partnerBooking(partner(subject, permission), bookingId).orElseThrow(BookingService::notFound);
        return repo.dispute(disputeId).filter(d -> d.bookingId().equals(bookingId))
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "dispute_not_found", "Dispute not found"));
    }

    private DisputeView anyDispute(UUID disputeId) {
        return repo.dispute(disputeId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "dispute_not_found", "Dispute not found"));
    }

    public List<ThreadMessageView> consumerDisputeMessages(String consumer, UUID bookingId, UUID disputeId) {
        ownDispute(consumer, bookingId, disputeId);
        return repo.disputeMessages(disputeId);
    }

    /** The company on the disputed booking joins the thread as a participant; deciding stays with Control. */
    public List<ThreadMessageView> partnerDisputeMessages(String subject, UUID bookingId, UUID disputeId) {
        ownPartnerDispute(subject, bookingId, disputeId, com.zangar.homeservices.security.Permission.DISPUTES_READ);
        return repo.disputeMessages(disputeId);
    }

    public List<ThreadMessageView> controlDisputeMessages(UUID disputeId) {
        anyDispute(disputeId);
        return repo.disputeMessages(disputeId);
    }

    public record PostedMessage(ThreadMessageView view, boolean created) {}

    public List<ThreadMessageView> proDisputeMessages(String subject, UUID disputeId) {
        repo.disputeForSpecialist(specialist(subject), disputeId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "dispute_not_found", "Dispute not found"));
        return repo.disputeMessages(disputeId);
    }

    /** The specialist on the disputed job joins the thread as a participant; deciding stays with Control. */
    @Transactional
    public PostedMessage proPostDisputeMessage(String subject, UUID disputeId, ThreadMessageInput req) {
        var d = repo.disputeForSpecialist(specialist(subject), disputeId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "dispute_not_found", "Dispute not found"));
        return postToDispute(subject, "pro", disputeId, d, req);
    }

    /** The company on the disputed booking joins the thread as `business`; deciding stays with Control. */
    @Transactional
    public PostedMessage partnerPostDisputeMessage(String subject, UUID bookingId, UUID disputeId, ThreadMessageInput req) {
        var d = ownPartnerDispute(subject, bookingId, disputeId, com.zangar.homeservices.security.Permission.DISPUTES_WRITE);
        return postToDispute(subject, "business", disputeId, d, req);
    }

    /**
     * Posts one thread message. The client-generated id makes a retry harmless: the same id replays the stored
     * message, while a fresh message must attach its photos atomically or nothing is kept. Only an open dispute
     * accepts messages; deciding it freezes the thread.
     */
    @Transactional
    public PostedMessage postDisputeMessage(String author, String role, UUID bookingId, UUID disputeId, ThreadMessageInput req) {
        DisputeView d = "control".equals(role) ? anyDispute(disputeId) : ownDispute(author, bookingId, disputeId);
        return postToDispute(author, role, disputeId, d, req);
    }

    private PostedMessage postToDispute(String author, String role, UUID disputeId, DisputeView d, ThreadMessageInput req) {
        String body = req.body().strip();
        List<UUID> photoIds = req.photoIds() == null ? List.of() : req.photoIds().stream().distinct().toList();
        if (req.photoIds() != null && photoIds.size() != req.photoIds().size()) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_photos", "A photo is listed twice");
        }
        boolean inserted = repo.insertDisputeMessage(req.id(), disputeId, role, author, body);
        if (!inserted) {
            var existing = repo.disputeMessage(req.id())
                    .filter(m -> disputeId.equals(messageDispute(req.id())));
            if (existing.isEmpty()) {
                throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "This message id belongs to another thread");
            }
            return new PostedMessage(existing.get(), false);
        }
        if (!"open".equals(d.status())) {
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "The dispute is already decided");
        }
        String owner = "control".equals(role) ? null : author;
        if (!repo.attachDisputePhotos(disputeId, req.id(), owner, photoIds)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_photos", "A photo is missing, not uploaded or already used");
        }
        return new PostedMessage(repo.disputeMessage(req.id()).orElseThrow(), true);
    }

    private UUID messageDispute(UUID messageId) {
        return repo.disputeMessageDispute(messageId).orElse(null);
    }

    /** The consumer withdraws an open dispute; the order timeline records it and the thread freezes. */
    @Transactional
    public DisputeView cancelDispute(String consumer, UUID bookingId, UUID disputeId) {
        var d = ownDispute(consumer, bookingId, disputeId);
        if (!repo.cancelDispute(disputeId, consumer)) {
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "Only an open dispute can be cancelled");
        }
        repo.addEvent(bookingId, "consumer", consumer, "dispute_cancelled", "completed", "completed", null);
        return anyDispute(disputeId);
    }

    // ---- dispute thread photos (own silo, same reserve/confirm contract as the other photo kinds) --------------------

    private ApiException threadPhotoNotFound() { return new ApiException(HttpStatus.NOT_FOUND, "photo_not_found", "Photo not found"); }

    private void removeThreadObject(String key, UUID id) {
        Runnable remove = () -> {
            try {
                storage.deleteImage(key);
            } catch (RuntimeException e) {
                log.warn("could not remove abandoned thread photo object {}", id);
            }
        };
        if (org.springframework.transaction.support.TransactionSynchronizationManager.isSynchronizationActive()) {
            org.springframework.transaction.support.TransactionSynchronizationManager.registerSynchronization(
                    new org.springframework.transaction.support.TransactionSynchronization() {
                        @Override public void afterCommit() { remove.run(); }
                    });
        } else {
            remove.run();
        }
    }

    /** Reserves a thread photo against an open dispute; nothing is stored when no provider is configured (503). */
    @Transactional
    public ThreadPhotoUpload requestDisputePhoto(String consumer, UUID bookingId, UUID disputeId, RequestThreadPhoto req) {
        return requestDisputePhotoFor(consumer, ownDispute(consumer, bookingId, disputeId), disputeId, req);
    }

    @Transactional
    public ThreadPhotoUpload partnerRequestDisputePhoto(String subject, UUID bookingId, UUID disputeId, RequestThreadPhoto req) {
        return requestDisputePhotoFor(subject, ownPartnerDispute(subject, bookingId, disputeId, com.zangar.homeservices.security.Permission.DISPUTES_WRITE), disputeId, req);
    }

    private ThreadPhotoUpload requestDisputePhotoFor(String owner, DisputeView d, UUID disputeId, RequestThreadPhoto req) {
        if (!"open".equals(d.status())) {
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "The dispute is already decided");
        }
        for (var stale : repo.staleDisputePhotos(owner, disputeId, clock.instant().minus(THREAD_PHOTO_TTL))) {
            if (repo.deleteOpenDisputePhoto(owner, disputeId, stale.id())) removeThreadObject(stale.storageKey(), stale.id());
        }
        if (repo.openDisputePhotos(owner, disputeId) >= MAX_THREAD_PHOTOS) {
            throw new ApiException(HttpStatus.CONFLICT, "photo_limit", "At most " + MAX_THREAD_PHOTOS + " unattached photos per dispute");
        }
        UUID id = UUID.randomUUID();
        String key = "dispute-photos/" + disputeId + "/" + id;
        PhotoStorage.UploadTarget target = storage.prepareUpload(key, req.contentType(), req.sizeBytes());
        repo.insertDisputePhoto(id, owner, disputeId, req.contentType(), req.sizeBytes(), key);
        return new ThreadPhotoUpload(BookingRepository.threadPhotoView(repo.disputePhoto(id).orElseThrow()), target.url(), target.expiresAt().toString());
    }

    /** Becomes `uploaded` only after storage holds an object of the announced size and image type. Idempotent. */
    @Transactional
    public ThreadPhotoView confirmDisputePhoto(String consumer, UUID bookingId, UUID disputeId, UUID photoId) {
        ownDispute(consumer, bookingId, disputeId);
        return confirmDisputePhotoFor(consumer, disputeId, photoId);
    }

    @Transactional
    public ThreadPhotoView partnerConfirmDisputePhoto(String subject, UUID bookingId, UUID disputeId, UUID photoId) {
        ownPartnerDispute(subject, bookingId, disputeId, com.zangar.homeservices.security.Permission.DISPUTES_WRITE);
        return confirmDisputePhotoFor(subject, disputeId, photoId);
    }

    private ThreadPhotoView confirmDisputePhotoFor(String owner, UUID disputeId, UUID photoId) {
        var p = repo.disputePhoto(photoId).filter(x -> x.owner().equals(owner) && disputeId.equals(photoDispute(x)))
                .orElseThrow(this::threadPhotoNotFound);
        if (!"uploaded".equals(p.status())) {
            if (!storage.confirmUpload(p.storageKey(), p.contentType(), p.sizeBytes())) {
                throw new ApiException(HttpStatus.CONFLICT, "not_uploaded", "The file has not reached storage yet");
            }
            repo.markDisputePhotoUploaded(photoId);
        }
        return BookingRepository.threadPhotoView(repo.disputePhoto(photoId).orElseThrow());
    }

    private UUID photoDispute(BookingRepository.ThreadPhoto p) {
        return repo.disputePhotoDispute(p.id()).orElse(null);
    }

    /** Short-lived read URL of an uploaded photo of this dispute (own booking for the consumer, any for Control). */
    public PhotoViewUrl disputePhotoUrl(String consumer, UUID bookingId, UUID disputeId, UUID photoId) {
        ownDispute(consumer, bookingId, disputeId);
        return disputePhotoUrlFor(disputeId, photoId);
    }

    public PhotoViewUrl partnerDisputePhotoUrl(String subject, UUID bookingId, UUID disputeId, UUID photoId) {
        ownPartnerDispute(subject, bookingId, disputeId, com.zangar.homeservices.security.Permission.DISPUTES_READ);
        return disputePhotoUrlFor(disputeId, photoId);
    }

    private PhotoViewUrl disputePhotoUrlFor(UUID disputeId, UUID photoId) {
        String key = repo.uploadedDisputePhotoKey(disputeId, photoId).orElseThrow(this::threadPhotoNotFound);
        PhotoStorage.UploadTarget t = storage.viewUrl(key);
        return new PhotoViewUrl(t.url(), t.expiresAt().toString());
    }

    public PhotoViewUrl controlDisputePhotoUrl(UUID disputeId, UUID photoId) {
        anyDispute(disputeId);
        String key = repo.uploadedDisputePhotoKey(disputeId, photoId).orElseThrow(this::threadPhotoNotFound);
        PhotoStorage.UploadTarget t = storage.viewUrl(key);
        return new PhotoViewUrl(t.url(), t.expiresAt().toString());
    }
}
