package com.zangar.homeservices.booking;

import com.zangar.homeservices.booking.CheckoutRepository.ProblemPhoto;
import com.zangar.homeservices.booking.Dtos.*;
import com.zangar.homeservices.web.ApiException;
import java.time.Clock;
import java.time.Duration;
import java.util.List;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

/**
 * What the order checkout needs besides the order itself: the customer's problem photos and the unfinished checkout (draft).
 * Problem photos are a separate table from the master's evidence; an unattached photo is visible to its owner only, an attached one to
 * the participants of that order.
 */
@Service
public class CheckoutService {
    private static final Logger log = LoggerFactory.getLogger(CheckoutService.class);
    static final int MAX_PROBLEM_PHOTOS = 5;
    static final Duration RESERVATION_TTL = Duration.ofHours(24);
    static final Duration DRAFT_TTL = Duration.ofDays(30);

    private final BookingRepository repo;
    private final CheckoutRepository checkout;
    private final SpecialistRepository specialists;
    private final PhotoStorage storage;
    private final Clock clock;
    private final ObjectMapper json;

    CheckoutService(BookingRepository repo, CheckoutRepository checkout,
                   SpecialistRepository specialists, PhotoStorage storage, Clock clock, ObjectMapper json) {
        this.repo = repo;
        this.checkout = checkout;
        this.specialists = specialists;
        this.storage = storage;
        this.clock = clock;
        this.json = json;
    }

    private static ApiException orderNotFound() { return new ApiException(HttpStatus.NOT_FOUND, "booking_not_found", "Booking request not found"); }

    private static ApiException photoNotFound() { return new ApiException(HttpStatus.NOT_FOUND, "photo_not_found", "Photo not found"); }

    private static ProblemPhotoView view(ProblemPhoto p) {
        return new ProblemPhotoView(p.id(), p.contentType(), p.sizeBytes(), p.status(), BookingRepository.iso(p.createdAt()));
    }

    // ---- photos before the order exists ------------------------------------------------------------------------------

    /** Reserves a photo and returns the upload URL. The server chooses the key; nothing is stored when no provider is configured (503). */
    @Transactional
    public OrderPhotoUpload requestPhoto(String owner, RequestOrderPhoto req) {
        checkout.lockOwner(owner);
        // Reservations that were never used (an abandoned checkout) are removed here, together with their objects.
        for (ProblemPhoto stale : checkout.staleProblemPhotos(owner, clock.instant().minus(RESERVATION_TTL))) {
            if (checkout.deleteOpenProblemPhoto(owner, stale.id())) removeObject(stale);
        }
        if (checkout.openProblemPhotos(owner) >= MAX_PROBLEM_PHOTOS) {
            throw new ApiException(HttpStatus.CONFLICT, "photo_limit", "At most " + MAX_PROBLEM_PHOTOS + " photos per order");
        }
        UUID id = UUID.randomUUID();
        String key = "order-photos/" + id;
        PhotoStorage.UploadTarget target = storage.prepareUpload(key, req.contentType(), req.sizeBytes());
        checkout.insertProblemPhoto(id, owner, req.contentType(), req.sizeBytes(), key);
        return new OrderPhotoUpload(view(checkout.problemPhoto(id).orElseThrow()), target.url(), target.expiresAt().toString());
    }

    /** Becomes `uploaded` only after storage holds an object of the announced size and image type. Idempotent. */
    @Transactional
    public ProblemPhotoView confirmPhoto(String owner, UUID id) {
        ProblemPhoto p = checkout.ownProblemPhoto(owner, id).orElseThrow(CheckoutService::photoNotFound);
        if (!"uploaded".equals(p.status())) {
            if (!storage.confirmUpload(p.storageKey(), p.contentType(), p.sizeBytes())) {
                throw new ApiException(HttpStatus.CONFLICT, "not_uploaded", "The file has not reached storage yet");
            }
            checkout.markProblemPhotoUploaded(id);
        }
        return view(checkout.problemPhoto(id).orElseThrow(CheckoutService::photoNotFound));
    }

    /** Removes an unattached photo (row and object). Idempotent; a photo that belongs to an order is refused. */
    @Transactional
    public void deletePhoto(String owner, UUID id) {
        var own = checkout.ownProblemPhoto(owner, id);
        if (own.isEmpty()) return;
        if (own.get().bookingId() != null) {
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "The photo already belongs to an order");
        }
        if (checkout.deleteOpenProblemPhoto(owner, id)) {
            removeObject(own.get());
        } else if (checkout.problemPhoto(id).map(x -> x.bookingId() != null).orElse(false)) {
            // attached by an order created in the meantime
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "The photo already belongs to an order");
        }
    }

    /** The object is removed only after the row deletion committed, so a rolled-back deletion never loses a stored object. */
    private void removeObject(ProblemPhoto p) {
        Runnable remove = () -> {
            try {
                storage.deleteImage(p.storageKey());
            } catch (RuntimeException e) {
                log.warn("could not remove abandoned photo object {}", p.id()); // the row is gone; a leftover object is never served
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

    /** The owner's own photo, also while it belongs to an unfinished checkout (restoring a draft after a restart). */
    public PhotoViewUrl ownPhotoUrl(String owner, UUID id) {
        ProblemPhoto p = checkout.ownProblemPhoto(owner, id).filter(x -> "uploaded".equals(x.status())).orElseThrow(CheckoutService::photoNotFound);
        return url(p);
    }

    private PhotoViewUrl url(ProblemPhoto p) {
        PhotoStorage.UploadTarget t = storage.viewUrl(p.storageKey());
        return new PhotoViewUrl(t.url(), t.expiresAt().toString());
    }

    // ---- photos of an existing order ---------------------------------------------------------------------------------

    private void consumerOrder(String consumer, UUID id) { repo.consumerBooking(consumer, id).orElseThrow(CheckoutService::orderNotFound); }

    private void partnerOrder(String subject, UUID id) {
        UUID partner = repo.partnerOf(subject).orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN, "not_a_partner", "No partner account is linked"));
        repo.partnerBooking(partner, id).orElseThrow(CheckoutService::orderNotFound);
    }

    private void proOrder(String subject, UUID id) {
        UUID sp = specialists.specialistOfSubject(subject).orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN, "not_a_specialist", "No specialist account is linked"));
        repo.proJob(sp, id).orElseThrow(CheckoutService::orderNotFound);
    }

    private List<ProblemPhotoView> photos(UUID id) { return checkout.problemPhotosOf(id).stream().map(CheckoutService::view).toList(); }

    private PhotoViewUrl orderPhotoUrl(UUID id, UUID photoId) {
        ProblemPhoto p = checkout.problemPhoto(photoId).filter(x -> id.equals(x.bookingId()) && "uploaded".equals(x.status())).orElseThrow(CheckoutService::photoNotFound);
        return url(p);
    }

    public List<ProblemPhotoView> consumerPhotos(String consumer, UUID id) { consumerOrder(consumer, id); return photos(id); }
    public List<ProblemPhotoView> partnerPhotos(String subject, UUID id) { partnerOrder(subject, id); return photos(id); }
    public List<ProblemPhotoView> proPhotos(String subject, UUID id) { proOrder(subject, id); return photos(id); }
    public PhotoViewUrl consumerPhotoUrl(String consumer, UUID id, UUID photoId) { consumerOrder(consumer, id); return orderPhotoUrl(id, photoId); }
    public PhotoViewUrl partnerPhotoUrl(String subject, UUID id, UUID photoId) { partnerOrder(subject, id); return orderPhotoUrl(id, photoId); }
    public PhotoViewUrl proPhotoUrl(String subject, UUID id, UUID photoId) { proOrder(subject, id); return orderPhotoUrl(id, photoId); }

    // ---- unfinished checkout -----------------------------------------------------------------------------------------

    /** The saved state of this customer's checkout for the service, or null. Opaque to the server. */
    public JsonNode draft(String owner, UUID serviceId) {
        return checkout.draft(owner, serviceId).map(this::parse).orElse(null);
    }

    private JsonNode parse(String s) {
        try { return json.readTree(s); } catch (RuntimeException e) { throw new IllegalStateException("stored draft is not JSON", e); }
    }

    @Transactional
    public void putDraft(String owner, UUID serviceId, JsonNode body) {
        if (body == null || !body.isObject()) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "The draft must be a JSON object");
        }
        String text = body.toString();
        if (text.length() > 12_000) throw new ApiException(HttpStatus.PAYLOAD_TOO_LARGE, "draft_too_large", "The draft is too large");
        if (repo.offerForBooking(serviceId).isEmpty()) {
            throw new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found");
        }
        checkout.deleteOldDrafts(owner, clock.instant().minus(DRAFT_TTL));
        checkout.putDraft(owner, serviceId, text);
    }

    @Transactional
    public void deleteDraft(String owner, UUID serviceId) { checkout.deleteDraft(owner, serviceId); }
}
