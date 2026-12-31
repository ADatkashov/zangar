package com.zangar.homeservices.orders.application.client;

import com.zangar.homeservices.booking.application.BookingAccess;
import com.zangar.homeservices.booking.application.BookingRecords;
import com.zangar.homeservices.booking.application.Dtos.BookingView;
import com.zangar.homeservices.booking.domain.BookingLifecycle;
import com.zangar.homeservices.disputes.application.client.ClientDisputeService;
import com.zangar.homeservices.media.domain.PhotoStorage;
import com.zangar.homeservices.orders.application.OrderDtos.*;
import com.zangar.homeservices.orders.infrastructure.OrdersRepository.Row;
import com.zangar.homeservices.orders.infrastructure.OrdersRepository;
import com.zangar.homeservices.reviews.application.ReviewDtos.ReviewView;
import com.zangar.homeservices.reviews.application.ReviewReader;
import com.zangar.homeservices.specialists.domain.PublicName;
import com.zangar.homeservices.web.ApiException;
import java.nio.charset.StandardCharsets;
import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.Base64;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * The customer's order management: the list with tabs, search and paging, the order history, documents and the completion
 * confirmation. Everything is read from stored data and scoped to the token's subject; another customer's order is indistinguishable from a
 * missing one (404). The status rules live in {@link BookingLifecycle}; this class only reports what they allow.
 */
@Service
public class ClientOrderService {
    static final Set<String> TABS = Set.of("active", "completed", "cancelled");
    static final int MAX_PAGE = 50;
    /** A job with a master that can be talked about: the contact action is offered from assignment until completion. */
    static final Set<String> CONTACT = Set.of("assigned", "accepted", "en_route", "arrived", "in_progress");

    private final OrdersRepository repo;
    private final BookingRecords bookings;
    private final BookingAccess access;
    private final ReviewReader reviews;
    private final ClientDisputeService disputes;
    private final PhotoStorage storage;

    ClientOrderService(OrdersRepository repo, BookingRecords bookings, BookingAccess access, ReviewReader reviews, ClientDisputeService disputes,
                       PhotoStorage storage) {
        this.repo = repo;
        this.bookings = bookings;
        this.access = access;
        this.reviews = reviews;
        this.disputes = disputes;
        this.storage = storage;
    }

    private static ApiException notFound() { return new ApiException(HttpStatus.NOT_FOUND, "booking_not_found", "Booking request not found"); }

    private static ApiException invalid(String message) { return new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", message); }

    private String url(String key) {
        if (key == null) return null;
        try {
            return storage.viewUrl(key).url();
        } catch (ApiException e) {
            return null; // no storage in this environment: the order is still valid without a picture
        }
    }

    // ---- list ---------------------------------------------------------------------------------------------------------

    @Transactional(readOnly = true)
    public OrderPage list(String consumer, String tab, String query, int limit, String cursor, String lang) {
        if (!TABS.contains(tab)) throw invalid("Unknown tab");
        if (limit < 1 || limit > MAX_PAGE) throw invalid("limit must be between 1 and " + MAX_PAGE);
        String q = query == null || query.isBlank() ? null : query.strip();
        if (q != null && q.length() > 60) throw invalid("The search text is too long");
        OffsetDateTime afterAt = null;
        UUID afterId = null;
        if (cursor != null && !cursor.isBlank()) {
            try {
                String[] parts = new String(Base64.getUrlDecoder().decode(cursor), StandardCharsets.UTF_8).split("\\|");
                afterAt = OffsetDateTime.parse(parts[0]);
                afterId = UUID.fromString(parts[1]);
            } catch (RuntimeException e) {
                throw invalid("Invalid cursor");
            }
        }
        List<Row> rows = repo.page(consumer, tab, q, lang, afterAt, afterId, limit + 1);
        boolean more = rows.size() > limit;
        if (more) rows = rows.subList(0, limit);
        List<OrderCard> items = new ArrayList<>();
        for (Row r : rows) items.add(card(r));
        String next = null;
        if (more) {
            Row last = rows.get(rows.size() - 1);
            next = Base64.getUrlEncoder().withoutPadding().encodeToString((last.createdAt() + "|" + last.id()).getBytes(StandardCharsets.UTF_8));
        }
        return new OrderPage(items, repo.total(consumer, tab, q), repo.counts(consumer), next);
    }

    static String tabOf(String status) {
        return OrdersRepository.ACTIVE.contains(status) ? "active" : "completed".equals(status) ? "completed" : "cancelled";
    }

    /**
     * The progress line from the server's own state machine: a status is reached only through the guarded transition that also writes its
     * event, so a step is done exactly when its event exists. Cancelled and declined orders have no progress line.
     */
    static List<Stage> stages(String status) {
        if (!OrdersRepository.ACTIVE.contains(status) && !"completed".equals(status)) return List.of();
        String masterCode = switch (status) {
            case "pending", "confirmed" -> "master_waiting";
            case "assigned", "accepted" -> "master_assigned";
            case "arrived" -> "master_arrived";
            default -> "master_en_route";
        };
        boolean masterDone = Set.of("in_progress", "completed").contains(status);
        String workState = "in_progress".equals(status) ? "current" : "completed".equals(status) ? "done" : "upcoming";
        return List.of(
                new Stage("accepted", "done"),
                new Stage(masterCode, masterDone ? "done" : "current"),
                new Stage("work", workState),
                new Stage("finish", "completed".equals(status) ? "done" : "upcoming"));
    }

    private OrderCard card(Row r) {
        Integer finalPrice = r.approvedCount() > 0 ? Integer.valueOf(r.approvedTotal())
                : "fixed".equals(r.priceType()) ? r.priceFrom() : null;
        boolean completed = "completed".equals(r.status());
        boolean cancelled = OrdersRepository.CANCELLED.contains(r.status());
        OffsetDateTime end = r.slot().plusMinutes(r.slotMinutes());
        return new OrderCard(r.id(), r.orderNumber(), r.status(), tabOf(r.status()), r.offerId(), r.title(), r.category(), url(r.imageKey()),
                OrdersRepository.iso(r.slot()), OrdersRepository.iso(end), r.street(), r.apartment(), r.priceType(), r.priceFrom(), r.currency(),
                completed ? finalPrice : null, OrdersRepository.iso(r.createdAt()), completed ? OrdersRepository.iso(r.completedAt()) : null,
                cancelled ? OrdersRepository.iso(r.cancelledAt()) : null, "cancelled".equals(r.status()) ? r.cancelReason() : null,
                r.specialistName() == null ? null : PublicName.of(r.specialistName()),
                r.reviewRating() == null ? null : new ReviewBrief(r.reviewRating(), Boolean.TRUE.equals(r.reviewPublished())), stages(r.status()),
                "pending".equals(r.status()) ? OrdersRepository.iso(r.decisionDeadline()) : null, r.autoDeclined(),
                r.paymentState(), r.unreadChatMessages(),
                r.discountTenge());
    }

    // ---- detail -------------------------------------------------------------------------------------------------------

    @Transactional(readOnly = true)
    public OrderDetail detail(String consumer, UUID id, String lang) {
        Row r = repo.one(consumer, id, lang).orElseThrow(ClientOrderService::notFound);
        BookingView view = bookings.consumerBooking(consumer, id).orElseThrow(ClientOrderService::notFound);
        OrderMaster master = null;
        if (r.specialistId() != null) {
            master = repo.master(r.specialistId(), lang).map(m -> new OrderMaster(PublicName.of(m.name()), url(m.photoKey()), m.specialty(),
                    m.verified(), m.rating(), m.reviews())).orElse(null);
        }
        ReviewView review = reviews.reviewWithPhotos(id).orElse(null);
        Boolean confirmed = repo.completionConfirmedAt(id).isPresent();
        var dispute = repo.latestDispute(id).orElse(null);
        boolean openDispute = dispute != null && "open".equals(dispute.status());
        String status = r.status();
        boolean completed = "completed".equals(status);
        OrderActions actions = new OrderActions(
                BookingLifecycle.CONSUMER_CANCEL.contains(status),
                BookingLifecycle.RESCHEDULABLE.contains(status),
                r.specialistId() != null && CONTACT.contains(status),
                completed && !confirmed && !openDispute,
                completed && !openDispute,
                completed && review == null,
                repo.hasProposedEstimate(id));
        return new OrderDetail(card(r), r.version(), r.note(), r.urgent(), r.materialsNeeded(), r.entrance(), r.floor(), r.addressComment(),
                view.photoCount(), master, repo.events(id), actions, review, repo.completionConfirmedAt(id).orElse(null), dispute,
                repo.workPhotos(id));
    }

    // ---- documents ----------------------------------------------------------------------------------------------------

    /**
     * Documents that really exist. The estimate is the master's own price proposals as stored; there is no document generator for a
     * completion act yet, so it is reported as not issued (never invented).
     */
    @Transactional(readOnly = true)
    public List<OrderDocument> documents(String consumer, UUID id) {
        repo.one(consumer, id, "ru").orElseThrow(ClientOrderService::notFound);
        List<EstimateLine> lines = repo.estimateLines(id);
        OrderDocument estimate = lines.isEmpty()
                ? new OrderDocument("estimate", "not_issued", null, null)
                : new OrderDocument("estimate", "available", lines.get(lines.size() - 1).createdAt(),
                        lines.stream().filter(l -> "approved".equals(l.status())).mapToInt(EstimateLine::amountTenge).sum());
        return List.of(estimate, new OrderDocument("completion_act", "not_issued", null, null));
    }

    @Transactional(readOnly = true)
    public EstimateDocument estimate(String consumer, UUID id, String lang) {
        Row r = repo.one(consumer, id, lang).orElseThrow(ClientOrderService::notFound);
        List<EstimateLine> lines = repo.estimateLines(id);
        if (lines.isEmpty()) throw new ApiException(HttpStatus.NOT_FOUND, "document_not_issued", "The estimate has not been issued yet");
        return new EstimateDocument(r.id(), r.orderNumber(), r.title(), r.specialistName() == null ? null : PublicName.of(r.specialistName()),
                lines.get(lines.size() - 1).createdAt(), lines, lines.stream().filter(l -> "approved".equals(l.status())).mapToInt(EstimateLine::amountTenge).sum(),
                r.currency() == null ? null : r.currency().trim());
    }

    // ---- completion -------------------------------------------------------------------------------------------------

    /** The customer confirms a completed job. Idempotent; refused while a dispute is open (the report must be decided first). */
    @Transactional
    public CompletionView confirmCompletion(String consumer, UUID id) {
        BookingView b = access.consumerBooking(consumer, id);
        if (!"completed".equals(b.status())) {
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "Only a completed job can be confirmed");
        }
        if (disputes.hasOpenDispute(id)) {
            throw new ApiException(HttpStatus.CONFLICT, "dispute_open", "Decide the open report first");
        }
        if (repo.insertCompletion(id, consumer)) {
            bookings.addEvent(id, "consumer", consumer, "completion_confirmed", b.status(), b.status(), null);
        }
        return repo.completion(id).orElseThrow();
    }

    public CompletionView completion(String consumer, UUID id) {
        access.consumerBooking(consumer, id);
        return repo.completion(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "completion_not_confirmed", "Not confirmed yet"));
    }
}
