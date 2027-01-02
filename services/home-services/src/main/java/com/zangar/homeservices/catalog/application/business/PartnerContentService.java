package com.zangar.homeservices.catalog.application.business;

import com.zangar.homeservices.catalog.application.CatalogImages;
import com.zangar.homeservices.catalog.application.ImageUploads.*;
import com.zangar.homeservices.catalog.application.PartnerContent.*;
import com.zangar.homeservices.catalog.infrastructure.OfferContentRepository;
import com.zangar.homeservices.partners.application.PartnerAccess;
import com.zangar.homeservices.partners.application.PartnerProfileService;
import com.zangar.homeservices.partners.domain.Permission;
import com.zangar.homeservices.web.ApiException;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;
import static com.zangar.homeservices.shared.Texts.blankToNull;

/** The owning partner's maintenance of service content; another tenant's service or specialist is indistinguishable from a missing one. */
@Service
public class PartnerContentService {
    private final OfferContentRepository repo;
    private final CatalogImages images;
    private final TransactionTemplate tx;

    private final PartnerAccess partners;
    private final PartnerProfileService profiles;

    PartnerContentService(OfferContentRepository repo, CatalogImages images, PartnerAccess partners,
                          PartnerProfileService profiles, PlatformTransactionManager transactions) {
        this.profiles = profiles;
        this.partners = partners;
        this.repo = repo;
        this.images = images;
        this.tx = new TransactionTemplate(transactions);
    }

    /** ADR 015: every content write, including the upload reservation, needs the same right as editing the offer. */
    private UUID writerOf(String subject) {
        return partners.require(subject, Permission.OFFERS_WRITE);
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
        ownOffer(writerOf(subject), id);
        return images.prepare("catalog/services/" + id, spec);
    }

    /** Every confirmation copies the image before the transaction and checks ownership again inside it. */
    public void confirmCover(String subject, UUID id, ImageSpec spec) {
        ownOffer(writerOf(subject), id);
        String key = images.confirm("catalog/services/" + id, spec);
        tx.executeWithoutResult(status -> {
            ownOffer(writerOf(subject), id);
            repo.setCover(id, key);
        });
    }

    public ImageUpload galleryUpload(String subject, UUID id, ImageSpec spec) {
        ownOffer(writerOf(subject), id);
        return images.prepare("catalog/services/" + id + "/gallery", spec);
    }

    public List<GalleryView> gallery(String subject, UUID id) {
        ownOffer(partners.require(subject, Permission.OFFERS_READ), id);
        return repo.gallery(id, images::url);
    }

    @Transactional
    public void hideImage(String subject, UUID id, UUID imageId) {
        ownOffer(writerOf(subject), id);
        if (repo.hideImage(id, imageId) == 0) throw new ApiException(HttpStatus.NOT_FOUND, "gallery_image_not_found", "Gallery image not found");
    }

    public void confirmImage(String subject, UUID id, ImageSpec spec) {
        ownOffer(writerOf(subject), id);
        String key = images.confirm("catalog/services/" + id + "/gallery", spec);
        tx.executeWithoutResult(status -> {
            ownOffer(writerOf(subject), id);
            repo.addImage(id, key, spec.revision());
        });
    }

    @Transactional
    public void setContent(String subject, UUID id, Content body) {
        ownOffer(writerOf(subject), id);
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
        UUID partner = writerOf(subject);
        ownOffer(partner, id);
        ownSpecialist(partner, specialistId);
        repo.linkSpecialist(id, specialistId);
    }

    @Transactional
    public void unlink(String subject, UUID id, UUID specialistId) {
        UUID partner = writerOf(subject);
        ownOffer(partner, id);
        ownSpecialist(partner, specialistId);
        repo.unlinkSpecialist(id, specialistId);
    }

    @Transactional
    public void setProfile(String subject, UUID id, Profile body) {
        ownSpecialist(writerOf(subject), id);
        repo.setSpecialistProfile(id, body.specialtyRu().strip(), blankToNull(body.specialtyKk()), blankToNull(body.specialtyEn()),
                body.experienceYears());
    }

    public ImageUpload photoUpload(String subject, UUID id, ImageSpec spec) {
        ownSpecialist(writerOf(subject), id);
        return images.prepare("catalog/specialists/" + id, spec);
    }

    public void confirmPhoto(String subject, UUID id, ImageSpec spec) {
        ownSpecialist(writerOf(subject), id);
        String key = images.confirm("catalog/specialists/" + id, spec);
        tx.executeWithoutResult(status -> {
            ownSpecialist(writerOf(subject), id);
            repo.setSpecialistPhoto(id, key);
        });
    }

    /** The company logo is company profile data: only a role that may edit the profile replaces it. */
    public ImageUpload logoUpload(String subject, ImageSpec spec) {
        return images.prepare(logoBase(subject), spec);
    }

    public void confirmLogo(String subject, ImageSpec spec) {
        profiles.setLogo(subject, images.confirm(logoBase(subject), spec));
    }

    private String logoBase(String subject) {
        return "business-logos/partners/" + partners.require(subject, Permission.PROFILE_WRITE);
    }
}
