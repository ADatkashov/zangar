package com.zangar.beauty.catalog.application;

import com.zangar.beauty.catalog.domain.CategoryView;
import com.zangar.beauty.catalog.domain.Cities;
import com.zangar.beauty.catalog.domain.Languages;
import com.zangar.beauty.catalog.domain.ServicePage;
import com.zangar.beauty.catalog.domain.ServiceView;
import com.zangar.beauty.catalog.infrastructure.CatalogRepository;
import com.zangar.beauty.web.ApiException;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Authenticated Beauty catalog reads. The client never supplies a tenant: partner,
 * city and the final localized strings are resolved from this service's own data.
 */
@Service
public class CatalogQueryService {
    private final CatalogRepository catalog;

    public CatalogQueryService(CatalogRepository catalog) {
        this.catalog = catalog;
    }

    @Transactional(readOnly = true)
    public List<CategoryView> categories(String lang) {
        return catalog.categories(Languages.language(lang));
    }

    @Transactional(readOnly = true)
    public ServicePage services(String city, String lang, String query, UUID categoryId, int page, int size) {
        String language = Languages.language(lang);
        String citySlug = Cities.orDefault(city);
        if (query.length() > 120 || page < 0 || size < 1 || size > 100) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Invalid catalog parameters");
        }
        long total = catalog.count(citySlug, categoryId, query.strip());
        List<ServiceView> fetched = catalog.search(citySlug, categoryId, query.strip(), size + 1, (long) page * size, language);
        List<ServiceView> items = List.copyOf(fetched.subList(0, Math.min(size, fetched.size())));
        return new ServicePage(citySlug, total, items, fetched.size() > size);
    }

    @Transactional(readOnly = true)
    public ServiceView service(UUID id, String lang) {
        return catalog.findPublished(id, Languages.language(lang))
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found"));
    }
}
