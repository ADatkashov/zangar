package com.zangar.homeservices.booking.application.client;

import com.zangar.dbrouting.domain.DomainRouting;
import com.zangar.homeservices.booking.application.BookingAccess;
import com.zangar.homeservices.booking.application.BookingExpiry;
import com.zangar.homeservices.booking.application.BookingSlotService;
import com.zangar.homeservices.booking.application.BookingTransitions;
import com.zangar.homeservices.booking.application.Dtos.*;
import com.zangar.homeservices.booking.application.OrderPolicyService;
import com.zangar.homeservices.booking.application.OrderQueryDtos.TimelineEntry;
import com.zangar.homeservices.booking.domain.BookingLifecycle;
import com.zangar.homeservices.booking.domain.BookingScope;
import com.zangar.homeservices.booking.domain.Offer;
import com.zangar.homeservices.booking.infrastructure.BookingEventRepository;
import com.zangar.homeservices.booking.infrastructure.BookingRepository;
import com.zangar.homeservices.booking.infrastructure.CheckoutRepository;
import com.zangar.homeservices.catalog.application.CatalogDtos.SlotView;
import com.zangar.homeservices.catalog.application.OfferCatalogService;
import com.zangar.homeservices.shared.Texts;
import com.zangar.homeservices.web.ApiException;
import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import java.util.regex.Pattern;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

/** The customer's booking: choosing a slot, creating the request and managing it until the master leaves. */
@Service
public class ClientBookingService {
    private static final Logger log = LoggerFactory.getLogger(ClientBookingService.class);
    private static final Pattern KEY = Pattern.compile("^[A-Za-z0-9_-]{8,64}$");

    private final OfferCatalogService catalog;
    private final BookingRepository repo;
    private final BookingEventRepository events;
    private final CheckoutRepository checkout;
    private final BookingSlotService availability;
    private final OrderPolicyService policy;
    private final BookingAccess access;
    private final BookingExpiry expiry;
    private final BookingTransitions transitions;
    private final Clock clock;
    private final TransactionTemplate tx;
    private final ObjectProvider<DomainRouting> routing;

    ClientBookingService(OfferCatalogService catalog, BookingRepository repo, BookingEventRepository events, CheckoutRepository checkout,
                         BookingSlotService availability, OrderPolicyService policy, BookingAccess access, BookingExpiry expiry,
                         BookingTransitions transitions, Clock clock, PlatformTransactionManager txManager,
                         ObjectProvider<DomainRouting> routing) {
        this.catalog = catalog;
        this.repo = repo;
        this.events = events;
        this.checkout = checkout;
        this.availability = availability;
        this.policy = policy;
        this.access = access;
        this.expiry = expiry;
        this.transitions = transitions;
        this.clock = clock;
        this.tx = new TransactionTemplate(txManager);
        this.routing = routing;
    }

    public List<SlotView> slots(UUID serviceId, LocalDate date) {
        return availability.slots(serviceId, date);
    }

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
        } catch (ApiException e) {
            if ("booking_limit_reached".equals(e.code())) policy.bookingRefused(consumer);
            throw e;
        }
    }

    private Created createIn(String consumer, String key, CreateBooking req) {
        var existing = repo.byIdempotency(consumer, key);
        if (existing.isPresent()) return replayOf(existing.get(), req);
        try {
            policy.requireMayBook(consumer); // after the replay: a retry of a created order is never refused
        } catch (ApiException e) {
            // The first attempt may have committed while this retry waited for it inside the gate.
            var first = repo.byIdempotency(consumer, key);
            if (first.isPresent()) return replayOf(first.get(), req);
            throw e;
        }

        Offer offer = repo.offerForBooking(req.serviceId())
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found"));
        Instant slot = req.slot().toInstant();
        availability.requireAvailable(offer, slot, null);
        availability.requireLeadTime("consumer", slot);
        checkPoint(offer, req);
        List<UUID> photoIds = req.photoIds() == null ? List.of() : req.photoIds().stream().distinct().toList();
        if (req.photoIds() != null && photoIds.size() != req.photoIds().size()) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_photos", "A photo is listed twice");
        }
        // The order belongs to the city of the service; there is no default city.
        routing.ifAvailable(r -> r.requireWritableCity(offer.city()));
        // A request nobody answered before the visit time is declined at that time at the latest.
        Instant deadline = clock.instant().plus(policy.decisionWindow());
        UUID id = repo.insertBooking(offer, consumer, slot, req, key, deadline.isBefore(slot) ? deadline : slot);
        if (!checkout.attachProblemPhotos(consumer, id, photoIds)) {
            // not the customer's, not uploaded, or already used by another order: the whole request is refused and nothing is kept
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_photos", "A photo is missing, not uploaded or already used");
        }
        events.addEvent(id, "consumer", consumer, "create", null, "pending", null);
        checkout.deleteDraft(consumer, offer.id());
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
        String url = catalog.coverUrl(v.serviceId());
        return new BookingView(v.id(), v.status(), v.serviceId(), v.serviceTitle(), v.slot(), v.street(), v.apartment(), v.note(),
                v.createdAt(), v.updatedAt(), v.version(), v.specialistName(), v.orderNumber(), v.urgent(), v.materialsNeeded(),
                v.priceType(), v.priceFrom(), v.currency(), v.latitude(), v.longitude(), v.entrance(), v.floor(), v.addressComment(),
                v.photoCount(), url, v.decisionDeadline(), v.cancelReasonCategory());
    }

    private Created replayOf(BookingRepository.Row row, CreateBooking req) {
        BookingView v = row.view();
        BookingReplay.requireMatch(v, req, checkout, events.rescheduled(v.id()));
        return new Created(withImage(v), true);
    }

    @Transactional
    public List<BookingView> mine(String consumer) {
        expiry.expireDue(null, consumer);
        return repo.consumerBookings(consumer);
    }

    @Transactional
    public BookingView mine(String consumer, UUID id) {
        access.consumerBooking(consumer, id);
        expiry.expireIfDue(id);
        return withImage(access.consumerBooking(consumer, id));
    }

    /**
     * The optional reason is kept on the cancel event (at most 300 characters) and shown back to this customer only;
     * the structured category (B5) is what the partner and the specialist may see.
     */
    @Transactional
    public BookingView cancel(String consumer, UUID id, String reason, String category) {
        var scope = BookingScope.ofConsumer(consumer);
        repo.statusOf(scope, id).orElseThrow(BookingAccess::notFound);
        expiry.expireIfDue(id);
        String detail = Texts.blankToNull(reason);
        transitions.move(scope, id, "consumer", consumer, "cancel", BookingLifecycle.CONSUMER_CANCEL, "cancelled", BookingLifecycle.KEEP, "The request can no longer be cancelled", detail);
        repo.setCancelReasonCategory(id, BookingLifecycle.cancelCategory(category, detail));
        return repo.consumerBooking(consumer, id).orElseThrow();
    }

    @Transactional
    public BookingView reschedule(String consumer, UUID id, OffsetDateTime slot) {
        transitions.rescheduleTo(BookingScope.ofConsumer(consumer), id, "consumer", consumer, slot, null);
        return repo.consumerBooking(consumer, id).orElseThrow();
    }

    @Transactional
    public List<TimelineEntry> timeline(String consumer, UUID id) {
        access.consumerBooking(consumer, id);
        expiry.expireIfDue(id);
        return events.timeline(id);
    }
}
