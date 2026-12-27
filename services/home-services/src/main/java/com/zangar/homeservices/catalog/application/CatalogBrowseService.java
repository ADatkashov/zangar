package com.zangar.homeservices.catalog.application;

import com.zangar.homeservices.catalog.application.BrowseViews.*;
import com.zangar.homeservices.catalog.domain.CatalogLanguage;
import com.zangar.homeservices.catalog.infrastructure.CatalogBrowseRepository;
import com.zangar.homeservices.web.ApiException;
import java.math.BigDecimal;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The catalog as guests and customers search it: validation and the city default. */
@Service
public class CatalogBrowseService {
    private final CatalogBrowseRepository repo;
    private final ViewerCity viewerCity;
    private final CatalogImages images;

    CatalogBrowseService(CatalogBrowseRepository repo, ViewerCity viewerCity, CatalogImages images) {
        this.repo = repo;
        this.viewerCity = viewerCity;
        this.images = images;
    }

    @Transactional(readOnly = true)
    public CategoryPage categories(String subject, String city, String lang, String query, UUID categoryId, int page, int size) {
        String language = CatalogLanguage.of(lang);
        if (query.length() > 120 || page < 0 || size < 1 || size > 100
                || (city != null && !city.matches("[a-z][a-z-]{1,39}"))) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Invalid catalog parameters");
        }
        String citySlug = city == null ? viewerCity.slug(subject) : city;
        if (!repo.cityActive(citySlug)) {
            throw new ApiException(HttpStatus.NOT_FOUND, "city_not_found", "City not found");
        }
        return repo.categories(language, citySlug, query, categoryId, page, size, images::url);
    }

    @Transactional(readOnly = true)
    public ServicePage services(String subject, String city, String lang, String query, UUID categoryId, String sort, Integer minPrice, Integer maxPrice, BigDecimal minRating, int page, int size) {
        String language = CatalogLanguage.of(lang);
        if (query.length() > 120 || page < 0 || size < 1 || size > 100
                || (city != null && !city.matches("[a-z][a-z-]{1,39}"))
                || (minPrice != null && minPrice < 0) || (maxPrice != null && maxPrice < 0)
                || (minPrice != null && maxPrice != null && maxPrice < minPrice)
                || (minRating != null && (minRating.signum() < 0 || minRating.compareTo(BigDecimal.valueOf(5)) > 0))) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Invalid catalog parameters");
        }
        String order = switch (sort) {
            case "popular" -> "o.featured DESC, demand DESC, o.created_at, o.id";
            case "price_asc" -> "offer_price(o.id, o.price_type, o.price_from), o.created_at, o.id";
            case "price_desc" -> "offer_price(o.id, o.price_type, o.price_from) DESC, o.created_at, o.id";
            case "rating" -> "rt.rating DESC NULLS LAST, coalesce(rt.n, 0) DESC, o.created_at, o.id";
            default -> throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Invalid sort");
        };
        String me = subject;
        String citySlug = city == null ? viewerCity.slug(me) : city;
        if (!repo.cityActive(citySlug)) {
            throw new ApiException(HttpStatus.NOT_FOUND, "city_not_found", "City not found");
        }
        return repo.services(language, citySlug, order, me, query, categoryId, minPrice, maxPrice, minRating, page, size, images::url);
    }

    @Transactional(readOnly = true)
    public MasterPage masters(String subject, String city, String lang, String query, int page, int size) {
        String language = CatalogLanguage.of(lang);
        if (query.length() > 120 || page < 0 || size < 1 || size > 100
                || (city != null && !city.matches("[a-z][a-z-]{1,39}"))) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Invalid catalog parameters");
        }
        String citySlug = city == null ? viewerCity.slug(subject) : city;
        if (!repo.cityActive(citySlug)) {
            throw new ApiException(HttpStatus.NOT_FOUND, "city_not_found", "City not found");
        }
        return repo.masters(language, citySlug, query, page, size, images::url);
    }

    @Transactional(readOnly = true)
    public CompanyPage companies(String subject, String city, String query, int page, int size) {
        if (query.length() > 120 || page < 0 || size < 1 || size > 100
                || (city != null && !city.matches("[a-z][a-z-]{1,39}"))) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Invalid catalog parameters");
        }
        String citySlug = city == null ? viewerCity.slug(subject) : city;
        if (!repo.cityActive(citySlug)) {
            throw new ApiException(HttpStatus.NOT_FOUND, "city_not_found", "City not found");
        }
        return repo.companies(citySlug, query, page, size, images::url);
    }
}
