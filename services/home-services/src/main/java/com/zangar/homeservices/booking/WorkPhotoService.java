package com.zangar.homeservices.booking;

import com.zangar.homeservices.booking.Dtos.*;
import com.zangar.homeservices.web.ApiException;
import com.zangar.homeservices.AfterCommit;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class WorkPhotoService {
    private static final Logger log = LoggerFactory.getLogger(WorkPhotoService.class);
    private final BookingRepository bookings;
    private final BookingEventRepository events;
    private final BookingAccess access;
    private final WorkPhotoRepository repo;
    private final PhotoStorage storage;

    WorkPhotoService(BookingRepository bookings, BookingEventRepository events, BookingAccess access, WorkPhotoRepository repo, PhotoStorage storage) {
        this.bookings = bookings;
        this.events = events;
        this.access = access;
        this.repo = repo;
        this.storage = storage;
    }

    static final int MAX_PHOTOS_PER_JOB = 20;
    static final Set<String> PHOTO_STATUSES = Set.of("arrived", "in_progress");

    /** Reserves a photo slot and returns the upload URL. The server picks the storage key; the client never chooses a path. */
    @Transactional
    public PhotoUpload requestPhoto(String subject, UUID id, RequestPhoto req) {
        UUID sp = access.specialist(subject);
        bookings.lockBooking(id);
        ProJobView job = bookings.proJob(sp, id).orElseThrow(BookingAccess::notFound);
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
        events.addEvent(id, "pro", subject, "photo_requested", job.status(), job.status(), req.kind());
        return new PhotoUpload(repo.photo(pid), target.url(), target.expiresAt().toString());
    }

    /** Marks the photo uploaded only after the storage confirms the object exists with the announced size. */
    @Transactional
    public PhotoView confirmPhoto(String subject, UUID id, UUID photoId) {
        UUID sp = access.specialist(subject);
        ProJobView job = bookings.proJob(sp, id).orElseThrow(BookingAccess::notFound);
        String[] meta = repo.photoKey(id, photoId, sp).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "photo_not_found", "Photo not found"));
        if (repo.photoReservationExpired(photoId)) {
            throw new ApiException(HttpStatus.CONFLICT, "photo_expired", "The upload window has closed; request a new photo");
        }
        if (!storage.confirmUpload(meta[0], meta[2], Long.parseLong(meta[1]))) {
            throw new ApiException(HttpStatus.CONFLICT, "not_uploaded", "The file has not reached storage yet");
        }
        if (repo.markUploaded(photoId)) {
            events.addEvent(id, "pro", subject, "photo_uploaded", job.status(), job.status(), null);
        }
        return repo.photo(photoId);
    }

    /**
     * Removes the specialist's own photo (row and object) while the job still accepts photos. Idempotent: an already removed photo is 204.
     * The object goes only after the row deletion committed, so a rolled-back deletion never loses a stored object; the freed slot counts again at once.
     */
    @Transactional
    public void deletePhoto(String subject, UUID id, UUID photoId) {
        UUID sp = access.specialist(subject);
        bookings.lockBooking(id);
        ProJobView job = bookings.proJob(sp, id).orElseThrow(BookingAccess::notFound);
        if (!PHOTO_STATUSES.contains(job.status())) {
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "Photos can be removed only after arrival and before completion");
        }
        repo.deletePhoto(id, photoId, sp).ifPresent(meta -> {
            events.addEvent(id, "pro", subject, "photo_deleted", job.status(), job.status(), meta[1]);
            AfterCommit.run(() -> {
                try {
                    storage.deleteImage(meta[0]);
                } catch (RuntimeException e) {
                    log.warn("could not remove deleted work photo object {}", photoId); // the row is gone; a leftover object is never served
                }
            });
        });
    }

    private PhotoViewUrl photoUrl(UUID id, UUID photoId) {
        String key = repo.uploadedPhotoKey(id, photoId).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "photo_not_found", "Photo not found"));
        PhotoStorage.UploadTarget t = storage.viewUrl(key);
        return new PhotoViewUrl(t.url(), t.expiresAt().toString());
    }

    public PhotoViewUrl proPhotoUrl(String subject, UUID id, UUID photoId) {
        bookings.proJob(access.specialist(subject), id).orElseThrow(BookingAccess::notFound);
        return photoUrl(id, photoId);
    }

    public PhotoViewUrl consumerPhotoUrl(String consumer, UUID id, UUID photoId) {
        bookings.consumerBooking(consumer, id).orElseThrow(BookingAccess::notFound);
        return photoUrl(id, photoId);
    }

    public PhotoViewUrl partnerPhotoUrl(String subject, UUID id, UUID photoId) {
        access.readableBooking(subject, id);
        return photoUrl(id, photoId);
    }

    /** Control reviews evidence of any order (disputes). Same private bucket and short-lived URLs as everyone else. */
    public List<PhotoView> controlPhotos(UUID id) {
        bookings.offerIdOf(id).orElseThrow(BookingAccess::notFound);
        return repo.photos(id, true);
    }

    public PhotoViewUrl controlPhotoUrl(UUID id, UUID photoId) {
        bookings.offerIdOf(id).orElseThrow(BookingAccess::notFound);
        return photoUrl(id, photoId);
    }

    public List<PhotoView> proPhotos(String subject, UUID id) {
        bookings.proJob(access.specialist(subject), id).orElseThrow(BookingAccess::notFound);
        return repo.photos(id, false);
    }

    public List<PhotoView> consumerPhotos(String consumer, UUID id) {
        bookings.consumerBooking(consumer, id).orElseThrow(BookingAccess::notFound);
        return repo.photos(id, true);
    }

    public List<PhotoView> partnerPhotos(String subject, UUID id) {
        access.readableBooking(subject, id);
        return repo.photos(id, true);
    }
}
