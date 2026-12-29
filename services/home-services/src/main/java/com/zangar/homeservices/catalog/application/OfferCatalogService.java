package com.zangar.homeservices.catalog.application;

import com.zangar.homeservices.catalog.application.CatalogDtos.*;
import com.zangar.homeservices.catalog.infrastructure.OfferCatalogRepository;
import com.zangar.homeservices.catalog.infrastructure.OfferLifecycleRepository;
import com.zangar.homeservices.web.ApiException;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ExecutionException;
import java.util.concurrent.FutureTask;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.TimeoutException;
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

    private record Listing(String city, UUID category) {}
    private final ConcurrentHashMap<Listing, FutureTask<List<ServiceView>>> inFlight = new ConcurrentHashMap<>();

    /** Only the public listing is identical for all viewers. Never share personalized reads or retain a cache. */
    public List<ServiceView> services(String city, UUID category) {
        Listing key = new Listing(city, category);
        var read = new FutureTask<>(() -> List.copyOf(repo.activeOffers(city, category)));
        var running = inFlight.putIfAbsent(key, read);
        if (running == null) {
            try {
                read.run();
            } finally {
                inFlight.remove(key, read);
            }
        }
        try {
            return (running == null ? read : running).get(3, TimeUnit.SECONDS);
        } catch (InterruptedException interrupted) {
            Thread.currentThread().interrupt();
            throw unavailable();
        } catch (TimeoutException timeout) {
            // Do not cancel the query for other callers or issue a second read during saturation.
            throw unavailable();
        } catch (ExecutionException failure) {
            if (failure.getCause() instanceof org.springframework.dao.QueryTimeoutException) throw unavailable();
            if (failure.getCause() instanceof RuntimeException runtime) throw runtime;
            if (failure.getCause() instanceof Error error) throw error;
            throw unavailable();
        }
    }

    private static ApiException unavailable() {
        return new ApiException(HttpStatus.SERVICE_UNAVAILABLE, "catalog_busy", "Catalog temporarily unavailable");
    }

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
