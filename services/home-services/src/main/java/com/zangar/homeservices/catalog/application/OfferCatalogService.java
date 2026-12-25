package com.zangar.homeservices.catalog.application;

import com.zangar.homeservices.booking.application.BookingAccess;
import com.zangar.homeservices.booking.infrastructure.ControlQueries;
import com.zangar.homeservices.catalog.application.CatalogDtos.*;
import com.zangar.homeservices.catalog.application.OfferDtos.*;
import com.zangar.homeservices.catalog.domain.OfferHours;
import com.zangar.homeservices.catalog.infrastructure.OfferCatalogRepository;
import com.zangar.homeservices.catalog.infrastructure.OfferLifecycleRepository;
import com.zangar.homeservices.web.ApiException;
import java.time.LocalTime;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class OfferCatalogService {
    private final OfferCatalogRepository repo;
    private final BookingAccess access;
    private final ControlQueries queries;
    private final OfferLifecycleRepository lifecycle;
    private final boolean moderationRequired;

    public OfferCatalogService(OfferCatalogRepository repo, BookingAccess access, ControlQueries queries, OfferLifecycleRepository lifecycle,
                        @org.springframework.beans.factory.annotation.Value("${zangar.catalog.moderation-required:false}") boolean moderationRequired) {
        this.repo = repo;
        this.access = access;
        this.queries = queries;
        this.lifecycle = lifecycle;
        this.moderationRequired = moderationRequired;
    }

    public List<ServiceView> services(String city, UUID category) { return repo.activeOffers(city, category); }

    public ServiceView service(UUID id) {
        return repo.activeOffer(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found"));
    }

    /** The public detail read. Only a customer-side open counts as a view: the business's own browsing does not. */
    @Transactional
    public ServiceView viewService(UUID id, boolean countView) {
        ServiceView v = service(id);
        if (countView) lifecycle.recordView(id);
        return v;
    }

    @Transactional
    public ServiceView createOffer(String subject, CreateOffer req) {
        UUID partner = access.partner(subject, com.zangar.homeservices.partners.domain.Permission.OFFERS_WRITE);
        OfferHours hours = OfferHours.checked(req.workStart(), req.workEnd(), req.slotMinutes());
        checkCategory(req.categoryId());
        UUID id = repo.createOffer(partner, req, hours, moderationRequired ? "pending" : "approved");
        return lifecycle.withAddons(repo.offerOf(partner, id).orElseThrow());
    }

    private void checkCategory(UUID categoryId) {
        if (categoryId != null && !repo.categoryActive(categoryId)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_category", "Unknown or inactive category");
        }
    }

    public List<CategoryView> categories() { return repo.categories(true); }

    /** Idempotent. Only the owning partner can deactivate; another tenant's offer is indistinguishable from a missing one. */
    @Transactional
    public ServiceView deactivateOffer(String subject, UUID id) {
        UUID partner = access.partner(subject, com.zangar.homeservices.partners.domain.Permission.OFFERS_WRITE);
        repo.deactivateOffer(partner, id);
        return partnerView(partner, id);
    }

    private ServiceView partnerView(UUID partner, UUID id) {
        return repo.offerOf(partner, id).map(lifecycle::withAddons).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found"));
    }

    /** The partner edits its own offer. Price, texts and the master change freely; working hours and the slot length only while no future request holds a slot. */
    @Transactional
    public ServiceView updateOffer(String subject, UUID id, UpdateOffer req) {
        UUID partner = access.partner(subject, com.zangar.homeservices.partners.domain.Permission.OFFERS_WRITE);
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
        UUID partner = access.partner(subject, com.zangar.homeservices.partners.domain.Permission.OFFERS_WRITE);
        if (repo.offerOf(partner, id).map(ServiceView::archived).orElse(false)) {
            throw new ApiException(HttpStatus.CONFLICT, "service_archived", "Restore the service before activating it");
        }
        repo.activateOffer(partner, id);
        return partnerView(partner, id);
    }

    public List<ServiceView> partnerOffers(String subject) {
        return lifecycle.withAddons(repo.offersOf(access.partner(subject, com.zangar.homeservices.partners.domain.Permission.OFFERS_READ)));
    }

    public List<CategoryView> controlCategories() { return repo.categories(false); }

    @Transactional
    public CategoryView createCategory(CategoryInput in) {
        UUID id = repo.createCategory(in);
        return repo.categories(false).stream().filter(c -> c.id().equals(id)).findFirst().orElseThrow();
    }

    @Transactional
    public CategoryView updateCategory(UUID id, CategoryInput in) {
        if (!repo.updateCategory(id, in)) throw new ApiException(HttpStatus.NOT_FOUND, "category_not_found", "Category not found");
        return repo.categories(false).stream().filter(c -> c.id().equals(id)).findFirst().orElseThrow();
    }

    public List<ControlServiceView> controlServices() { return queries.controlServices(); }

    @Transactional
    public List<ControlServiceView> setServiceActive(UUID id, boolean active) {
        if (!repo.setOfferActive(id, active)) throw new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found");
        return queries.controlServices();
    }
}
