package com.zangar.homeservices.catalog.application;

import com.zangar.homeservices.catalog.application.HomeViews.*;
import com.zangar.homeservices.catalog.domain.CatalogLanguage;
import com.zangar.homeservices.catalog.infrastructure.HomeRepository;
import com.zangar.homeservices.web.ApiException;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

/** The client Home screen: one aggregated read. Image URLs are short-lived; the city comes from the user's own profile. */
@Service
public class HomeService {
    static final String DEFAULT_CITY = "almaty";
    static final int POPULAR_LIMIT = 10;

    private final HomeRepository repo;
    private final CatalogImages images;

    HomeService(HomeRepository repo, CatalogImages images) {
        this.repo = repo;
        this.images = images;
    }

    /** The city of the caller's profile, or the default. */
    public String citySlug(String subject) {
        return repo.profileCity(subject).orElse(DEFAULT_CITY);
    }

    /** {@code jwt} may be absent: anonymous callers get unread 0 and no favourite flags. */
    public HomeView home(String me, String lang, String cityParam) {
        String l = CatalogLanguage.of(lang);
        if (cityParam != null && !cityParam.matches("[a-z][a-z-]{1,39}")) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Invalid city");
        }
        String slug = cityParam == null ? citySlug(me) : cityParam;
        if (cityParam != null && !repo.cityActive(slug)) {
            throw new ApiException(HttpStatus.NOT_FOUND, "city_not_found", "City not found");
        }
        City city = repo.city(slug, l)
                .orElseThrow(() -> new ApiException(HttpStatus.SERVICE_UNAVAILABLE, "city_not_configured", "The default city is not configured"));

        long unread = repo.unread(me);
        return new HomeView(city, unread, repo.banners(city.slug(), l, images::url), repo.categories(city.slug(), l),
                repo.popular(me, city.slug(), POPULAR_LIMIT, images::url));
    }
}
