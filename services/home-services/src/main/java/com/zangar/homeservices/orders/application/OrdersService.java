package com.zangar.homeservices.orders.application;

import com.zangar.homeservices.AfterCommit;
import com.zangar.homeservices.booking.application.BookingService;
import com.zangar.homeservices.booking.application.Dtos.BookingView;
import com.zangar.homeservices.booking.application.Dtos.PhotoViewUrl;
import com.zangar.homeservices.booking.application.Dtos.ReviewView;
import com.zangar.homeservices.booking.application.Dtos.SubmitReview;
import com.zangar.homeservices.booking.infrastructure.BookingEventRepository;
import com.zangar.homeservices.booking.infrastructure.BookingRepository;
import com.zangar.homeservices.media.domain.PhotoStorage;
import com.zangar.homeservices.orders.application.OrderDtos.*;
import com.zangar.homeservices.orders.infrastructure.OrdersRepository;
import com.zangar.homeservices.orders.infrastructure.OrdersRepository.Row;
import com.zangar.homeservices.web.ApiException;
import java.nio.charset.StandardCharsets;
import java.time.Clock;
import java.time.Duration;
import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.Base64;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * The customer's order management: the list with tabs, search and paging, the order history, documents, and the review with criteria and
 * photos. Everything is read from stored data and scoped to the token's subject; another customer's order is indistinguishable from a
 * missing one (404). The status rules live in {@link BookingService}; this class only reports what they allow.
 */
@Service
public class OrdersService {
    private static final Logger log = LoggerFactory.getLogger(OrdersService.class);
    static final Set<String> TABS = Set.of("active", "completed", "cancelled");
    static final int MAX_PAGE = 50;
    static final int MAX_REVIEW_PHOTOS = 5;
    static final Duration RESERVATION_TTL = Duration.ofHours(24);
    /** A job with a master that can be talked about: the contact action is offered from assignment until completion. */
    static final Set<String> CONTACT = Set.of("assigned", "accepted", "en_route", "arrived", "in_progress");

    private final OrdersRepository repo;
    private final BookingRepository bookings;
    private final BookingEventRepository events;
    private final PhotoStorage storage;
    private final Clock clock;

    OrdersService(OrdersRepository repo, BookingRepository bookings, BookingEventRepository events, PhotoStorage storage, Clock clock) {
        this.repo = repo;
        this.bookings = bookings;
        this.events = events;
        this.storage = storage;
        this.clock = clock;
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
                r.specialistName() == null ? null : publicName(r.specialistName()),
                r.reviewRating() == null ? null : new ReviewBrief(r.reviewRating(), Boolean.TRUE.equals(r.reviewPublished())), stages(r.status()),
                "pending".equals(r.status()) ? OrdersRepository.iso(r.decisionDeadline()) : null, r.autoDeclined());
    }

    /** "Ерлан Сериков" -> "Ерлан С.": the surname never leaves the server in full. */
    public static String publicName(String full) {
        String[] parts = full.strip().split("\\s+");
        if (parts.length < 2) return parts[0];
        String last = parts[parts.length - 1];
        return parts[0] + " " + last.substring(0, last.offsetByCodePoints(0, 1)).toUpperCase() + ".";
    }

    // ---- detail -------------------------------------------------------------------------------------------------------

    @Transactional(readOnly = true)
    public OrderDetail detail(String consumer, UUID id, String lang) {
        Row r = repo.one(consumer, id, lang).orElseThrow(OrdersService::notFound);
        BookingView view = bookings.consumerBooking(consumer, id).orElseThrow(OrdersService::notFound);
        OrderMaster master = null;
        if (r.specialistId() != null) {
            master = repo.master(r.specialistId(), lang).map(m -> new OrderMaster(publicName(m.name()), url(m.photoKey()), m.specialty(),
                    m.verified(), m.rating(), m.reviews())).orElse(null);
        }
        ReviewView review = review(id).orElse(null);
        Boolean confirmed = repo.completionConfirmedAt(id).isPresent();
        var dispute = repo.latestDispute(id).orElse(null);
        boolean openDispute = dispute != null && "open".equals(dispute.status());
        String status = r.status();
        boolean completed = "completed".equals(status);
        OrderActions actions = new OrderActions(
                BookingService.CONSUMER_CANCEL.contains(status),
                BookingService.RESCHEDULABLE.contains(status),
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
        repo.one(consumer, id, "ru").orElseThrow(OrdersService::notFound);
        List<EstimateLine> lines = repo.estimateLines(id);
        OrderDocument estimate = lines.isEmpty()
                ? new OrderDocument("estimate", "not_issued", null, null)
                : new OrderDocument("estimate", "available", lines.get(lines.size() - 1).createdAt(),
                        lines.stream().filter(l -> "approved".equals(l.status())).mapToInt(EstimateLine::amountTenge).sum());
        return List.of(estimate, new OrderDocument("completion_act", "not_issued", null, null));
    }

    @Transactional(readOnly = true)
    public EstimateDocument estimate(String consumer, UUID id, String lang) {
        Row r = repo.one(consumer, id, lang).orElseThrow(OrdersService::notFound);
        List<EstimateLine> lines = repo.estimateLines(id);
        if (lines.isEmpty()) throw new ApiException(HttpStatus.NOT_FOUND, "document_not_issued", "The estimate has not been issued yet");
        return new EstimateDocument(r.id(), r.orderNumber(), r.title(), r.specialistName() == null ? null : publicName(r.specialistName()),
                lines.get(lines.size() - 1).createdAt(), lines, lines.stream().filter(l -> "approved".equals(l.status())).mapToInt(EstimateLine::amountTenge).sum(),
                r.currency() == null ? null : r.currency().trim());
    }

    // ---- reviews ------------------------------------------------------------------------------------------------------

    /** The review with its photos, or empty. */
    java.util.Optional<ReviewView> review(UUID booking) {
        return bookings.review(booking).map(v -> new ReviewView(v.id(), v.bookingId(), v.rating(), v.comment(), v.createdAt(), v.criteria(),
                v.published(), OrdersRepository.photoViews(repo.photosOfReview(v.id()))));
    }

    /**
     * One review per completed order of this customer. The order row is locked, so two concurrent submissions cannot both pass the check;
     * the unique index on the booking is the final guard. Photos are attached atomically with the review: if any is missing, foreign or
     * already used, nothing is kept.
     */
    @Transactional
    public ReviewView submitReview(String consumer, UUID id, SubmitReview req) {
        bookings.lockBooking(id);
        BookingView b = bookings.consumerBooking(consumer, id).orElseThrow(OrdersService::notFound);
        if (!"completed".equals(b.status())) {
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "Only a completed job can be reviewed");
        }
        String comment = req.comment() == null || req.comment().isBlank() ? null : req.comment().strip();
        if (comment != null && comment.codePointCount(0, comment.length()) > 500) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "The comment is at most 500 characters");
        }
        List<UUID> photoIds = req.photoIds() == null ? List.of() : req.photoIds().stream().distinct().toList();
        if (req.photoIds() != null && photoIds.size() != req.photoIds().size()) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_photos", "A photo is listed twice");
        }
        UUID reviewId = UUID.randomUUID();
        try {
            bookings.insertReview(reviewId, id, consumer, req.rating(), comment, Boolean.TRUE.equals(req.punctual()),
                    Boolean.TRUE.equals(req.quality()), Boolean.TRUE.equals(req.tidy()));
        } catch (DuplicateKeyException e) {
            throw new ApiException(HttpStatus.CONFLICT, "already_reviewed", "This job already has a review");
        }
        if (!repo.attachPhotos(consumer, reviewId, photoIds)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_photos", "A photo is missing, not uploaded or already used");
        }
        events.addEvent(id, "consumer", consumer, "review", b.status(), b.status(), null);
        return review(id).orElseThrow();
    }

    public ReviewView consumerReview(String consumer, UUID id) {
        bookings.consumerBooking(consumer, id).orElseThrow(OrdersService::notFound);
        return review(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "review_not_found", "No review yet"));
    }

    // ---- review photos --------------------------------------------------------------------------------------------------

    private static ApiException photoNotFound() { return new ApiException(HttpStatus.NOT_FOUND, "photo_not_found", "Photo not found"); }

    /** Reserves a photo and returns the upload URL; nothing is stored when no provider is configured (503). */
    @Transactional
    public ReviewPhotoUpload requestPhoto(String owner, RequestReviewPhoto req) {
        repo.lockOwner(owner);
        for (var stale : repo.stalePhotos(owner, clock.instant().minus(RESERVATION_TTL))) {
            if (repo.deleteOpenPhoto(owner, stale.id())) removeObject(stale.storageKey(), stale.id());
        }
        if (repo.openPhotos(owner) >= MAX_REVIEW_PHOTOS) {
            throw new ApiException(HttpStatus.CONFLICT, "photo_limit", "At most " + MAX_REVIEW_PHOTOS + " photos per review");
        }
        UUID id = UUID.randomUUID();
        String key = "review-photos/" + id;
        PhotoStorage.UploadTarget target = storage.prepareUpload(key, req.contentType(), req.sizeBytes());
        repo.insertPhoto(id, owner, req.contentType(), req.sizeBytes(), key);
        return new ReviewPhotoUpload(OrdersRepository.view(repo.photo(id).orElseThrow()), target.url(), target.expiresAt().toString());
    }

    /** Becomes `uploaded` only after storage holds an object of the announced size and image type. Idempotent. */
    @Transactional
    public ReviewPhotoView confirmPhoto(String owner, UUID id) {
        var p = repo.ownPhoto(owner, id).orElseThrow(OrdersService::photoNotFound);
        if (!"uploaded".equals(p.status())) {
            if (!storage.confirmUpload(p.storageKey(), p.contentType(), p.sizeBytes())) {
                throw new ApiException(HttpStatus.CONFLICT, "not_uploaded", "The file has not reached storage yet");
            }
            repo.markPhotoUploaded(id);
        }
        return OrdersRepository.view(repo.photo(id).orElseThrow(OrdersService::photoNotFound));
    }

    /** Removes an unattached photo (row and object). Idempotent; a photo of a published review is refused. */
    @Transactional
    public void deletePhoto(String owner, UUID id) {
        var own = repo.ownPhoto(owner, id);
        if (own.isEmpty()) return;
        if (own.get().reviewId() != null) {
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "The photo already belongs to a review");
        }
        if (repo.deleteOpenPhoto(owner, id)) {
            removeObject(own.get().storageKey(), id);
        } else if (repo.photo(id).map(x -> x.reviewId() != null).orElse(false)) {
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "The photo already belongs to a review");
        }
    }

    private void removeObject(String key, UUID id) {
        AfterCommit.run(() -> {
            try {
                storage.deleteImage(key);
            } catch (RuntimeException e) {
                log.warn("could not remove abandoned review photo object {}", id); // the row is gone; a leftover object is never served
            }
        });
    }

    /** The owner's own photo while it is still unattached (the preview before sending). */
    public PhotoViewUrl ownPhotoUrl(String owner, UUID id) {
        var p = repo.ownPhoto(owner, id).filter(x -> "uploaded".equals(x.status())).orElseThrow(OrdersService::photoNotFound);
        return view(p.storageKey());
    }

    /** A photo of the customer's review of this order. */
    public PhotoViewUrl reviewPhotoUrl(String consumer, UUID bookingId, UUID photoId) {
        bookings.consumerBooking(consumer, bookingId).orElseThrow(OrdersService::notFound);
        var review = bookings.review(bookingId).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "review_not_found", "No review yet"));
        var p = repo.photoOfReview(review.id(), photoId).orElseThrow(OrdersService::photoNotFound);
        return view(p.storageKey());
    }

    public PhotoViewUrl controlReviewPhoto(UUID reviewId, UUID photoId) {
        return view(repo.photoOfReview(reviewId, photoId).orElseThrow(OrdersService::photoNotFound).storageKey());
    }

    private PhotoViewUrl view(String key) {
        PhotoStorage.UploadTarget t = storage.viewUrl(key);
        return new PhotoViewUrl(t.url(), t.expiresAt().toString());
    }
}
