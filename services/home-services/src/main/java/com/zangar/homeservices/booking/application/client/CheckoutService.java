package com.zangar.homeservices.booking.application.client;

import com.zangar.homeservices.AfterCommit;
import com.zangar.homeservices.booking.application.Dtos.*;
import com.zangar.homeservices.booking.application.OrderProblemPhotos;
import com.zangar.homeservices.booking.infrastructure.BookingRepository;
import com.zangar.homeservices.booking.infrastructure.CheckoutRepository.ProblemPhoto;
import com.zangar.homeservices.booking.infrastructure.CheckoutRepository;
import com.zangar.homeservices.media.application.SealedUploads;
import com.zangar.homeservices.media.domain.PhotoStorage;
import com.zangar.homeservices.web.ApiException;
import java.time.Clock;
import java.time.Duration;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

/** What the customer's checkout needs before the order exists: problem photos and the unfinished draft. */
@Service
public class CheckoutService {
    private static final Logger log = LoggerFactory.getLogger(CheckoutService.class);
    static final int MAX_PROBLEM_PHOTOS = 5;
    static final Duration RESERVATION_TTL = Duration.ofHours(24);
    static final Duration DRAFT_TTL = Duration.ofDays(30);

    private final BookingRepository repo;
    private final CheckoutRepository checkout;
    private final PhotoStorage storage;
    private final SealedUploads uploads;
    private final Clock clock;
    private final ObjectMapper json;

    CheckoutService(BookingRepository repo, CheckoutRepository checkout, PhotoStorage storage, Clock clock, ObjectMapper json, SealedUploads uploads) {
        this.uploads = uploads;
        this.repo = repo;
        this.checkout = checkout;
        this.storage = storage;
        this.clock = clock;
        this.json = json;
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
        return new OrderPhotoUpload(OrderProblemPhotos.view(checkout.problemPhoto(id).orElseThrow()), target.url(), target.expiresAt().toString());
    }

    /**
     * Becomes `uploaded` only after storage holds an object of the announced size and image type. Idempotent.
     * Not transactional: copying the image must not hold a pooled connection; the one write is conditional on `requested`.
     */
    public ProblemPhotoView confirmPhoto(String owner, UUID id) {
        ProblemPhoto p = checkout.ownProblemPhoto(owner, id).orElseThrow(OrderProblemPhotos::photoNotFound);
        if (!"uploaded".equals(p.status())) {
            String key = uploads.seal(p.storageKey(), p.contentType(), p.sizeBytes());
            if (key == null) {
                throw new ApiException(HttpStatus.CONFLICT, "not_uploaded", "The file has not reached storage yet");
            }
            checkout.markProblemPhotoUploaded(id, key);
            if (checkout.problemPhoto(id).isEmpty()) uploads.forget(key); // removed meanwhile
        }
        return OrderProblemPhotos.view(checkout.problemPhoto(id).orElseThrow(OrderProblemPhotos::photoNotFound));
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
        AfterCommit.run(() -> {
            try {
                storage.deletePhoto(p.storageKey());
            } catch (RuntimeException e) {
                log.warn("could not remove abandoned photo object"); // the row is gone; a leftover object is never served
            }
        });
    }

    /** The owner's own photo, also while it belongs to an unfinished checkout (restoring a draft after a restart). */
    public PhotoViewUrl ownPhotoUrl(String owner, UUID id) {
        ProblemPhoto p = checkout.ownProblemPhoto(owner, id).filter(x -> "uploaded".equals(x.status())).orElseThrow(OrderProblemPhotos::photoNotFound);
        return OrderProblemPhotos.url(storage, p);
    }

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
