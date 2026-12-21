package com.zangar.homeservices.booking;

import com.zangar.homeservices.booking.Dtos.*;
import com.zangar.homeservices.web.ApiException;
import java.time.Clock;
import java.time.Duration;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class DisputeService {
    private static final Logger log = LoggerFactory.getLogger(DisputeService.class);
    private final DisputeRepository repo;
    private final BookingRepository bookings;
    private final BookingEventRepository events;
    private final BookingAccess access;
    private final Clock clock;
    private final PhotoStorage storage;

    DisputeService(DisputeRepository repo, BookingRepository bookings, BookingEventRepository events, BookingAccess access,
                   Clock clock, PhotoStorage storage) {
        this.repo = repo;
        this.bookings = bookings;
        this.events = events;
        this.access = access;
        this.clock = clock;
        this.storage = storage;
    }

    public List<ProDisputeView> proDisputes(String subject) { return repo.proDisputesOf(access.specialist(subject)); }

    @Transactional
    public DisputeView openDispute(String consumer, UUID id, OpenDispute req) {
        BookingView b = bookings.consumerBooking(consumer, id).orElseThrow(BookingAccess::notFound);
        if (!"completed".equals(b.status())) {
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "A dispute can be opened for a completed job");
        }
        UUID did = UUID.randomUUID();
        try {
            repo.insertDispute(did, id, consumer, req.reason(), req.description().strip());
        } catch (DuplicateKeyException e) {
            throw new ApiException(HttpStatus.CONFLICT, "dispute_open", "This job already has an open dispute");
        }
        events.addEvent(id, "consumer", consumer, "dispute_opened", b.status(), b.status(), req.reason());
        return repo.dispute(did).orElseThrow();
    }

    public List<DisputeView> consumerDisputes(String consumer, UUID id) {
        bookings.consumerBooking(consumer, id).orElseThrow(BookingAccess::notFound);
        return repo.disputes(id);
    }

    public List<DisputeView> partnerDisputes(String subject, UUID id) {
        access.partner(subject, com.zangar.homeservices.security.Permission.DISPUTES_READ);
        access.readableBooking(subject, id);
        return repo.disputes(id);
    }

    public List<ControlDisputeView> controlDisputes() { return repo.controlDisputes(); }

    @Transactional
    public DisputeView resolveDispute(String actor, UUID disputeId, ResolveDispute req) {
        DisputeView d = repo.dispute(disputeId).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "dispute_not_found", "Dispute not found"));
        if (!repo.resolveDispute(disputeId, req.outcome(), req.resolution().strip(), actor)) {
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "The dispute is already decided");
        }
        events.addEvent(d.bookingId(), "control", actor, "dispute_" + req.outcome(), "completed", "completed", null);
        return repo.dispute(disputeId).orElseThrow();
    }

    // ---- dispute threads --------------------------------------------------------------------------------------------

    static final int MAX_THREAD_PHOTOS = 5;
    private static final Duration THREAD_PHOTO_TTL = Duration.ofHours(24);

    private DisputeView ownDispute(String consumer, UUID bookingId, UUID disputeId) {
        bookings.consumerBooking(consumer, bookingId).orElseThrow(BookingAccess::notFound);
        return repo.dispute(disputeId).filter(d -> d.bookingId().equals(bookingId))
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "dispute_not_found", "Dispute not found"));
    }

    private DisputeView ownPartnerDispute(String subject, UUID bookingId, UUID disputeId, com.zangar.homeservices.security.Permission permission) {
        access.partner(subject, permission);
        access.readableBooking(subject, bookingId);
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
        repo.disputeForSpecialist(access.specialist(subject), disputeId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "dispute_not_found", "Dispute not found"));
        return repo.disputeMessages(disputeId);
    }

    /** The specialist on the disputed job joins the thread as a participant; deciding stays with Control. */
    @Transactional
    public PostedMessage proPostDisputeMessage(String subject, UUID disputeId, ThreadMessageInput req) {
        var d = repo.disputeForSpecialist(access.specialist(subject), disputeId)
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
        events.addEvent(bookingId, "consumer", consumer, "dispute_cancelled", "completed", "completed", null);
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
        return new ThreadPhotoUpload(DisputeRepository.threadPhotoView(repo.disputePhoto(id).orElseThrow()), target.url(), target.expiresAt().toString());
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
        return DisputeRepository.threadPhotoView(repo.disputePhoto(photoId).orElseThrow());
    }

    private UUID photoDispute(DisputeRepository.ThreadPhoto p) {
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

    private static final Set<String> DISPUTE_STATUSES = Set.of("open", "resolved", "rejected", "cancelled");

    /** All disputes of the caller's partner bookings; an unknown status filter is a 400, never silently ignored. */
    public List<PartnerDisputeView> partnerDisputesAll(String subject, String status) {
        if (status != null && !DISPUTE_STATUSES.contains(status)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Request validation failed");
        }
        UUID partner = access.partner(subject, com.zangar.homeservices.security.Permission.DISPUTES_READ);
        return repo.partnerDisputesAll(partner, access.readScope(subject), status);
    }
}
