package com.zangar.homeservices.catalog.application.business;

import com.zangar.homeservices.catalog.application.OfferDtos.CreateOffer;
import com.zangar.homeservices.catalog.application.OfferDtos.UpdateOffer;
import com.zangar.homeservices.catalog.application.CatalogDtos.*;
import com.zangar.homeservices.catalog.domain.OfferHours;
import com.zangar.homeservices.catalog.infrastructure.OfferCatalogRepository;
import com.zangar.homeservices.catalog.infrastructure.OfferLifecycleRepository;
import com.zangar.homeservices.partners.application.PartnerAccess;
import com.zangar.homeservices.partners.domain.Permission;
import com.zangar.homeservices.web.ApiException;
import java.time.LocalTime;
import java.util.List;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The company's own offers; another tenant's offer is indistinguishable from a missing one. */
@Service
public class PartnerOfferService {
    private final OfferCatalogRepository repo;
    private final OfferLifecycleRepository lifecycle;
    private final PartnerAccess partners;

    private final boolean moderationRequired;

    PartnerOfferService(OfferCatalogRepository repo, OfferLifecycleRepository lifecycle, PartnerAccess partners,
                        @Value("${zangar.catalog.moderation-required:false}") boolean moderationRequired) {
        this.repo = repo;
        this.lifecycle = lifecycle;
        this.partners = partners;
        this.moderationRequired = moderationRequired;
    }

    @Transactional
    public ServiceView createOffer(String subject, CreateOffer req) {
        UUID partner = partners.require(subject, Permission.OFFERS_WRITE);
        OfferHours hours = OfferHours.checked(req.workStart(), req.workEnd(), req.slotMinutes());
        checkCity(req.city());
        if (req.categoryId() == null) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "category_required", "A category is required");
        }
        checkCategory(req.categoryId());
        UUID id = repo.createOffer(partner, req, hours, moderationRequired ? "pending" : "approved");
        return lifecycle.withAddons(repo.offerOf(partner, id).orElseThrow());
    }

    /** The city of a new service becomes the city of its orders, so it has to exist in the directory and be active. */
    private void checkCity(String city) {
        if (!repo.cityActive(city)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_city", "Unknown or inactive city");
        }
    }

    private void checkCategory(UUID categoryId) {
        if (categoryId != null && !repo.categoryActive(categoryId)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_category", "Unknown or inactive category");
        }
    }

    /** Idempotent. Only the owning partner can deactivate; another tenant's offer is indistinguishable from a missing one. */
    @Transactional
    public ServiceView deactivateOffer(String subject, UUID id) {
        UUID partner = partners.require(subject, Permission.OFFERS_WRITE);
        repo.deactivateOffer(partner, id);
        return partnerView(partner, id);
    }

    private ServiceView partnerView(UUID partner, UUID id) {
        return repo.offerOf(partner, id).map(lifecycle::withAddons).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found"));
    }

    /** The partner edits its own offer. Price, texts and the master change freely; working hours and the slot length only while no future request holds a slot. */
    @Transactional
    public ServiceView updateOffer(String subject, UUID id, UpdateOffer req) {
        UUID partner = partners.require(subject, Permission.OFFERS_WRITE);
        ServiceView current = repo.offerOf(partner, id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found"));
        if (current.archived()) throw new ApiException(HttpStatus.CONFLICT, "service_archived", "Restore the service before editing it");
        OfferHours hours = OfferHours.checked(req.workStart(), req.workEnd(), req.slotMinutes());
        boolean scheduleChanged = !hours.start().equals(LocalTime.parse(current.hours().start()))
                || !hours.end().equals(LocalTime.parse(current.hours().end()))
                || hours.minutes() != current.slotMinutes();
        if (scheduleChanged && repo.openFutureBookings(id) > 0) {
            throw new ApiException(HttpStatus.CONFLICT, "schedule_locked", "Working hours cannot change while future requests hold slots");
        }
        checkCategory(req.categoryId());
        repo.updateOffer(partner, id, req, hours);
        return partnerView(partner, id);
    }

    /** Idempotent counterpart of deactivate. */
    @Transactional
    public ServiceView activateOffer(String subject, UUID id) {
        UUID partner = partners.require(subject, Permission.OFFERS_WRITE);
        if (repo.offerOf(partner, id).map(ServiceView::archived).orElse(false)) {
            throw new ApiException(HttpStatus.CONFLICT, "service_archived", "Restore the service before activating it");
        }
        repo.activateOffer(partner, id);
        return partnerView(partner, id);
    }

    public List<ServiceView> partnerOffers(String subject) {
        return lifecycle.withAddons(repo.offersOf(partners.require(subject, Permission.OFFERS_READ)));
    }
}
