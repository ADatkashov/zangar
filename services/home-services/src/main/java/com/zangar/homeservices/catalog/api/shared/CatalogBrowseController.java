package com.zangar.homeservices.catalog.api.shared;

import com.zangar.homeservices.catalog.application.BrowseViews.*;
import com.zangar.homeservices.catalog.application.CatalogBrowseService;
import java.math.BigDecimal;
import java.util.UUID;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

/** The catalog search tabs. Public: a consumer token personalizes city and favourites. */
@RestController
@RequestMapping("/api/v1")
class CatalogBrowseController {
    private final CatalogBrowseService browse;

    CatalogBrowseController(CatalogBrowseService browse) {
        this.browse = browse;
    }

    @GetMapping("/me/catalog/categories")
    @Transactional(readOnly = true)
    CategoryPage categories(@AuthenticationPrincipal Jwt jwt,
                            @RequestParam(required = false) String city,
                            @RequestParam(defaultValue = "ru") String lang,
                            @RequestParam(defaultValue = "") String query,
                            @RequestParam(required = false) UUID categoryId,
                            @RequestParam(defaultValue = "0") int page,
                            @RequestParam(defaultValue = "20") int size) {
        return browse.categories(jwt == null ? "" : jwt.getSubject(), city, lang, query, categoryId, page, size);
    }

    /**
     * Concrete services of a category (or matching a search) in a city: only active offers, with the main photo, price, published
     * rating and the caller's favourite flag. The category list above stays the entry point; this answers "what is inside a category".
     */
    @GetMapping("/me/catalog/services")
    @Transactional(readOnly = true)
    ServicePage services(@AuthenticationPrincipal Jwt jwt,
                         @RequestParam(required = false) String city,
                         @RequestParam(defaultValue = "ru") String lang,
                         @RequestParam(defaultValue = "") String query,
                         @RequestParam(required = false) UUID categoryId,
                         @RequestParam(defaultValue = "popular") String sort,
                         @RequestParam(required = false) Integer minPrice,
                         @RequestParam(required = false) Integer maxPrice,
                         @RequestParam(required = false) BigDecimal minRating,
                         @RequestParam(defaultValue = "0") int page,
                         @RequestParam(defaultValue = "20") int size) {
        return browse.services(jwt == null ? "" : jwt.getSubject(), city, lang, query, categoryId, sort, minPrice, maxPrice, minRating, page, size);
    }

    /**
     * Active specialists of partners who sell in the city, for the Masters search tab. Only the public name
     * ("Алмат С.") leaves the server; the rating counts published reviews on completed jobs only.
     */
    @GetMapping("/me/catalog/masters")
    @Transactional(readOnly = true)
    MasterPage masters(@AuthenticationPrincipal Jwt jwt,
                       @RequestParam(required = false) String city,
                       @RequestParam(defaultValue = "ru") String lang,
                       @RequestParam(defaultValue = "") String query,
                       @RequestParam(defaultValue = "0") int page,
                       @RequestParam(defaultValue = "20") int size) {
        return browse.masters(jwt == null ? "" : jwt.getSubject(), city, lang, query, page, size);
    }

    /**
     * Partners selling active services in the city, for the Companies search tab. The rating counts published
     * reviews on completed orders of the partner's offers; the cover is the first active offer's main photo.
     */
    @GetMapping("/me/catalog/companies")
    @Transactional(readOnly = true)
    CompanyPage companies(@AuthenticationPrincipal Jwt jwt,
                          @RequestParam(required = false) String city,
                          @RequestParam(defaultValue = "") String query,
                          @RequestParam(defaultValue = "0") int page,
                          @RequestParam(defaultValue = "20") int size) {
        return browse.companies(jwt == null ? "" : jwt.getSubject(), city, query, page, size);
    }
}
