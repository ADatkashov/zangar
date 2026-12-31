package com.zangar.homeservices.catalog.application.client;

import com.zangar.homeservices.catalog.application.BrowseViews.ServiceItem;
import com.zangar.homeservices.catalog.application.CatalogImages;
import com.zangar.homeservices.catalog.domain.CatalogLanguage;
import com.zangar.homeservices.catalog.infrastructure.FavoriteRepository;
import com.zangar.homeservices.web.ApiException;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The customer's favourite services. Both changes are idempotent. */
@Service
public class FavoriteService {
    private final FavoriteRepository repo;
    private final CatalogImages images;

    FavoriteService(FavoriteRepository repo, CatalogImages images) {
        this.repo = repo;
        this.images = images;
    }

    @Transactional(readOnly = true)
    public List<ServiceItem> favorites(String subject, String lang) {
        return repo.favorites(subject, CatalogLanguage.of(lang), images::url);
    }

    /** Only services that can be ordered now can be added. */
    @Transactional
    public void add(String subject, UUID serviceId) {
        if (!repo.orderable(serviceId)) throw new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found");
        repo.add(subject, serviceId);
    }

    @Transactional
    public void remove(String subject, UUID serviceId) {
        repo.remove(subject, serviceId);
    }
}
