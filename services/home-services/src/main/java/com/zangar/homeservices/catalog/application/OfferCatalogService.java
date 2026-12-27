package com.zangar.homeservices.catalog.application;

import com.zangar.homeservices.catalog.application.CatalogDtos.*;
import com.zangar.homeservices.catalog.infrastructure.OfferCatalogRepository;
import com.zangar.homeservices.catalog.infrastructure.OfferLifecycleRepository;
import com.zangar.homeservices.web.ApiException;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The public catalog reads. */
@Service
public class OfferCatalogService {
    private final OfferCatalogRepository repo;
    private final OfferLifecycleRepository lifecycle;

    OfferCatalogService(OfferCatalogRepository repo, OfferLifecycleRepository lifecycle) {
        this.repo = repo;
        this.lifecycle = lifecycle;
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

    public List<CategoryView> categories() { return repo.categories(true); }

    /** Short-lived URL of the service's cover, or null. */
    public String coverUrl(UUID offerId) { return repo.offerCoverUrl(offerId); }
}
