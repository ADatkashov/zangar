package com.zangar.homeservices.catalog.application.business;

import com.zangar.homeservices.catalog.application.CatalogImages;
import com.zangar.homeservices.catalog.application.ImageUploads.*;
import com.zangar.homeservices.catalog.application.PartnerContent.*;
import com.zangar.homeservices.catalog.infrastructure.OfferContentRepository;
import com.zangar.homeservices.web.ApiException;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import static com.zangar.homeservices.shared.Texts.blankToNull;

/** The owning partner's maintenance of service content; another tenant's service or specialist is indistinguishable from a missing one. */
@Service
public class PartnerContentService {
    private final OfferContentRepository repo;
    private final CatalogImages images;

    PartnerContentService(OfferContentRepository repo, CatalogImages images) {
        this.repo = repo;
        this.images = images;
    }

    private UUID partnerOf(String subject) {
        return repo.partnerOf(subject).orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN, "not_a_partner", "No partner account is linked"));
    }

    private void ownOffer(UUID partner, UUID offer) {
        if (!repo.ownsOffer(partner, offer)) throw new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found");
    }

    private void ownSpecialist(UUID partner, UUID specialist) {
        if (!repo.ownsSpecialist(partner, specialist)) {
            throw new ApiException(HttpStatus.NOT_FOUND, "specialist_not_found", "Specialist not found");
        }
    }

    public ImageUpload coverUpload(String subject, UUID id, ImageSpec spec) {
        ownOffer(partnerOf(subject), id);
        return images.prepare("catalog/services/" + id, spec);
    }

    @Transactional
    public void confirmCover(String subject, UUID id, ImageSpec spec) {
        ownOffer(partnerOf(subject), id);
        repo.setCover(id, images.confirm("catalog/services/" + id, spec));
    }

    public ImageUpload galleryUpload(String subject, UUID id, ImageSpec spec) {
        ownOffer(partnerOf(subject), id);
        return images.prepare("catalog/services/" + id + "/gallery", spec);
    }

    public List<GalleryView> gallery(String subject, UUID id) {
        ownOffer(partnerOf(subject), id);
        return repo.gallery(id, images::url);
    }

    @Transactional
    public void hideImage(String subject, UUID id, UUID imageId) {
        ownOffer(partnerOf(subject), id);
        if (repo.hideImage(id, imageId) == 0) throw new ApiException(HttpStatus.NOT_FOUND, "gallery_image_not_found", "Gallery image not found");
    }

    @Transactional
    public void confirmImage(String subject, UUID id, ImageSpec spec) {
        ownOffer(partnerOf(subject), id);
        String key = images.confirm("catalog/services/" + id + "/gallery", spec);
        repo.addImage(id, key, spec.revision());
    }

    @Transactional
    public void setContent(String subject, UUID id, Content body) {
        ownOffer(partnerOf(subject), id);
        repo.setContent(id, blankToNull(body.titleKk()), blankToNull(body.titleEn()), blankToNull(body.summaryKk()), blankToNull(body.summaryEn()),
                body.priceType(), body.warrantyMonths());
        List<UUID> existing = repo.activeWorkIds(id);
        for (int i = 0; i < body.works().size(); i++) {
            WorkItem w = body.works().get(i);
            if (i < existing.size()) {
                repo.updateWork(existing.get(i), w.titleRu().strip(), blankToNull(w.titleKk()), blankToNull(w.titleEn()));
            } else {
                repo.insertWork(id, w.titleRu().strip(), blankToNull(w.titleKk()), blankToNull(w.titleEn()), i);
            }
        }
        for (int i = body.works().size(); i < existing.size(); i++) {
            repo.deactivateWork(existing.get(i));
        }
    }

    @Transactional
    public void link(String subject, UUID id, UUID specialistId) {
        UUID partner = partnerOf(subject);
        ownOffer(partner, id);
        ownSpecialist(partner, specialistId);
        repo.linkSpecialist(id, specialistId);
    }

    @Transactional
    public void unlink(String subject, UUID id, UUID specialistId) {
        UUID partner = partnerOf(subject);
        ownOffer(partner, id);
        ownSpecialist(partner, specialistId);
        repo.unlinkSpecialist(id, specialistId);
    }

    @Transactional
    public void setProfile(String subject, UUID id, Profile body) {
        ownSpecialist(partnerOf(subject), id);
        repo.setSpecialistProfile(id, body.specialtyRu().strip(), blankToNull(body.specialtyKk()), blankToNull(body.specialtyEn()),
                body.experienceYears());
    }

    public ImageUpload photoUpload(String subject, UUID id, ImageSpec spec) {
        ownSpecialist(partnerOf(subject), id);
        return images.prepare("catalog/specialists/" + id, spec);
    }

    @Transactional
    public void confirmPhoto(String subject, UUID id, ImageSpec spec) {
        ownSpecialist(partnerOf(subject), id);
        repo.setSpecialistPhoto(id, images.confirm("catalog/specialists/" + id, spec));
    }
}
