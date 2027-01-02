package com.zangar.homeservices.jobs.application;

import com.zangar.homeservices.AfterCommit;
import com.zangar.homeservices.booking.application.BookingAccess;
import com.zangar.homeservices.booking.application.Dtos.*;
import com.zangar.homeservices.jobs.application.JobDtos.*;
import com.zangar.homeservices.booking.application.BookingRecords;
import com.zangar.homeservices.specialists.application.SpecialistAccess;
import com.zangar.homeservices.jobs.infrastructure.WorkPhotoRepository;
import com.zangar.homeservices.media.application.SealedUploads;
import com.zangar.homeservices.media.domain.PhotoStorage;
import com.zangar.homeservices.web.ApiException;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

@Service
public class WorkPhotoService {
    private final BookingRecords bookings;
    private final SpecialistAccess specialists;
    private final BookingAccess access;
    private final WorkPhotoRepository repo;
    private final PhotoStorage storage;
    private final SealedUploads uploads;
    private final TransactionTemplate tx;

    WorkPhotoService(BookingRecords bookings, SpecialistAccess specialists, BookingAccess access, WorkPhotoRepository repo, PhotoStorage storage, SealedUploads uploads,
                     PlatformTransactionManager transactions) {
        this.uploads = uploads;
        this.bookings = bookings;
        this.specialists = specialists;
        this.access = access;
        this.repo = repo;
        this.storage = storage;
        this.tx = new TransactionTemplate(transactions);
    }

    static final int MAX_PHOTOS_PER_JOB = 20;
    static final Set<String> PHOTO_STATUSES = Set.of("arrived", "in_progress");

    /** Reserves a photo slot and returns the upload URL. The server picks the storage key; the client never chooses a path. */
    @Transactional
    public PhotoUpload requestPhoto(String subject, UUID id, RequestPhoto req) {
        UUID sp = specialists.specialist(subject);
        bookings.lock(id);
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
        bookings.addEvent(id, "pro", subject, "photo_requested", job.status(), job.status(), req.kind());
        return new PhotoUpload(repo.photo(pid), target.url(), target.expiresAt().toString());
    }

    /** The specialist's own photo, only while photos can still be added: a finished job keeps its record. */
    @Transactional
    public void deletePhoto(String subject, UUID id, UUID photoId) {
        UUID sp = specialists.specialist(subject);
        bookings.lock(id);
        ProJobView job = bookings.proJob(sp, id).orElseThrow(BookingAccess::notFound);
        if (!PHOTO_STATUSES.contains(job.status())) {
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "Photos can be removed after arrival and before completion");
        }
        String key = repo.deletePhoto(id, photoId, sp).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "photo_not_found", "Photo not found"));
        bookings.addEvent(id, "pro", subject, "photo_deleted", job.status(), job.status(), null);
        AfterCommit.run(() -> uploads.forget(key));
    }

    /**
     * Marks the photo uploaded only after the storage confirms the object exists with the announced size. The image is
     * copied before the transaction, so no pooled connection waits on storage.
     */
    public PhotoView confirmPhoto(String subject, UUID id, UUID photoId) {
        UUID sp = specialists.specialist(subject);
        bookings.proJob(sp, id).orElseThrow(BookingAccess::notFound);
        String[] meta = repo.photoKey(id, photoId, sp).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "photo_not_found", "Photo not found"));
        if (repo.photoReservationExpired(photoId)) {
            throw new ApiException(HttpStatus.CONFLICT, "photo_expired", "The upload window has closed; request a new photo");
        }
        if (repo.uploadedPhotoKey(id, photoId).isPresent()) return repo.photo(photoId); // the upload key is gone by now
        String key = uploads.seal(meta[0], meta[2], Long.parseLong(meta[1]));
        if (key == null) {
            throw new ApiException(HttpStatus.CONFLICT, "not_uploaded", "The file has not reached storage yet");
        }
        tx.executeWithoutResult(status -> record(subject, sp, id, photoId, key));
        if (repo.photoKey(id, photoId, sp).isEmpty()) {
            uploads.forget(key);
            throw new ApiException(HttpStatus.NOT_FOUND, "photo_not_found", "Photo not found");
        }
        return repo.photo(photoId);
    }

    private void record(String subject, UUID sp, UUID id, UUID photoId, String key) {
        ProJobView job = bookings.proJob(sp, id).orElseThrow(BookingAccess::notFound); // re-checks that the job is still this specialist's
        if (repo.markUploaded(photoId, key)) {
            bookings.addEvent(id, "pro", subject, "photo_uploaded", job.status(), job.status(), null);
        }
    }

    private PhotoViewUrl photoUrl(UUID id, UUID photoId) {
        String key = repo.uploadedPhotoKey(id, photoId).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "photo_not_found", "Photo not found"));
        PhotoStorage.UploadTarget t = storage.viewUrl(key);
        return new PhotoViewUrl(t.url(), t.expiresAt().toString());
    }

    public PhotoViewUrl proPhotoUrl(String subject, UUID id, UUID photoId) {
        bookings.proJob(specialists.specialist(subject), id).orElseThrow(BookingAccess::notFound);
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
        bookings.proJob(specialists.specialist(subject), id).orElseThrow(BookingAccess::notFound);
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
