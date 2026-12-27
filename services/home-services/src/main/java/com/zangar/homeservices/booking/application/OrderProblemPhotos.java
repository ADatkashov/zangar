package com.zangar.homeservices.booking.application;

import com.zangar.homeservices.booking.application.Dtos.*;
import com.zangar.homeservices.booking.infrastructure.BookingRepository;
import com.zangar.homeservices.booking.infrastructure.CheckoutRepository.ProblemPhoto;
import com.zangar.homeservices.booking.infrastructure.CheckoutRepository;
import com.zangar.homeservices.media.domain.PhotoStorage;
import com.zangar.homeservices.partners.application.PartnerAccess;
import com.zangar.homeservices.shared.WireTime;
import com.zangar.homeservices.specialists.application.SpecialistAccess;
import com.zangar.homeservices.web.ApiException;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

/**
 * The customer's problem photos as the participants of an order see them (a table separate from the master's evidence): the owner,
 * the company of the order and its assigned specialist. An unattached photo is visible to its owner only.
 */
@Service
public class OrderProblemPhotos {
    private final BookingRepository repo;
    private final CheckoutRepository checkout;
    private final PartnerAccess partners;
    private final SpecialistAccess specialists;
    private final PhotoStorage storage;

    OrderProblemPhotos(BookingRepository repo, CheckoutRepository checkout, PartnerAccess partners, SpecialistAccess specialists,
                       PhotoStorage storage) {
        this.repo = repo;
        this.checkout = checkout;
        this.partners = partners;
        this.specialists = specialists;
        this.storage = storage;
    }

    private static ApiException orderNotFound() { return new ApiException(HttpStatus.NOT_FOUND, "booking_not_found", "Booking request not found"); }

    public static ApiException photoNotFound() { return new ApiException(HttpStatus.NOT_FOUND, "photo_not_found", "Photo not found"); }

    public static ProblemPhotoView view(ProblemPhoto p) {
        return new ProblemPhotoView(p.id(), p.contentType(), p.sizeBytes(), p.status(), WireTime.iso(p.createdAt()));
    }

    public static PhotoViewUrl url(PhotoStorage storage, ProblemPhoto p) {
        PhotoStorage.UploadTarget t = storage.viewUrl(p.storageKey());
        return new PhotoViewUrl(t.url(), t.expiresAt().toString());
    }

    // ---- photos of an existing order ---------------------------------------------------------------------------------

    private void consumerOrder(String consumer, UUID id) { repo.consumerBooking(consumer, id).orElseThrow(OrderProblemPhotos::orderNotFound); }

    private void partnerOrder(String subject, UUID id) {
        UUID partner = partners.linkedPartner(subject);
        repo.partnerBooking(partner, id).orElseThrow(OrderProblemPhotos::orderNotFound);
    }

    private void proOrder(String subject, UUID id) {
        UUID sp = specialists.linkedSpecialist(subject);
        repo.proJob(sp, id).orElseThrow(OrderProblemPhotos::orderNotFound);
    }

    private List<ProblemPhotoView> photos(UUID id) { return checkout.problemPhotosOf(id).stream().map(OrderProblemPhotos::view).toList(); }

    private PhotoViewUrl orderPhotoUrl(UUID id, UUID photoId) {
        ProblemPhoto p = checkout.problemPhoto(photoId).filter(x -> id.equals(x.bookingId()) && "uploaded".equals(x.status())).orElseThrow(OrderProblemPhotos::photoNotFound);
        return url(storage, p);
    }

    public List<ProblemPhotoView> consumerPhotos(String consumer, UUID id) { consumerOrder(consumer, id); return photos(id); }
    public List<ProblemPhotoView> partnerPhotos(String subject, UUID id) { partnerOrder(subject, id); return photos(id); }
    public List<ProblemPhotoView> proPhotos(String subject, UUID id) { proOrder(subject, id); return photos(id); }
    public PhotoViewUrl consumerPhotoUrl(String consumer, UUID id, UUID photoId) { consumerOrder(consumer, id); return orderPhotoUrl(id, photoId); }
    public PhotoViewUrl partnerPhotoUrl(String subject, UUID id, UUID photoId) { partnerOrder(subject, id); return orderPhotoUrl(id, photoId); }
    public PhotoViewUrl proPhotoUrl(String subject, UUID id, UUID photoId) { proOrder(subject, id); return orderPhotoUrl(id, photoId); }
}
