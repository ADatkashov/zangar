package com.zangar.beauty.salon.api.shared;

import com.zangar.beauty.shared.Routed;
import com.zangar.beauty.catalog.application.CatalogQueryService;
import com.zangar.beauty.catalog.domain.CategoryView;
import com.zangar.beauty.catalog.domain.Cities;
import com.zangar.beauty.catalog.domain.Languages;
import com.zangar.beauty.salon.application.SalonQueryService;
import com.zangar.beauty.salon.domain.ReviewPage;
import com.zangar.beauty.salon.domain.SalonDetail;
import com.zangar.beauty.salon.domain.SalonPage;
import com.zangar.beauty.salon.domain.SalonSearch;
import java.math.BigDecimal;
import java.util.List;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/** Anonymous reads for guests and signed-in consumers. */
@RestController
public class PublicSalonController {
    private final SalonQueryService salons;
    private final CatalogQueryService catalog;

    public PublicSalonController(SalonQueryService salons, CatalogQueryService catalog) {
        this.salons = salons;
        this.catalog = catalog;
    }

    @GetMapping("/api/v1/public/categories")
    @Routed(Routed.By.PRIMARY)
    @PreAuthorize("permitAll()")
    List<CategoryView> categories(@RequestParam(defaultValue = Languages.DEFAULT) String lang) {
        return catalog.categories(lang);
    }

    @GetMapping("/api/v1/public/salons")
    @Routed(Routed.By.CITY)
    @PreAuthorize("permitAll()")
    SalonPage salons(
            @RequestParam(required = false) String city,
            @RequestParam(required = false) UUID categoryId,
            @RequestParam(defaultValue = "") String query,
            @RequestParam(defaultValue = "rating") String sort,
            @RequestParam(required = false) BigDecimal lat,
            @RequestParam(required = false) BigDecimal lon,
            @RequestParam(defaultValue = "false") boolean availableToday,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        return salons.search(new SalonSearch(Cities.orDefault(city), categoryId, query.strip(), sort, lat, lon,
                availableToday, page, size));
    }

    @GetMapping("/api/v1/public/salons/{id}")
    @Routed(Routed.By.SALON)
    @PreAuthorize("permitAll()")
    SalonDetail salon(@PathVariable UUID id, @RequestParam(defaultValue = Languages.DEFAULT) String lang) {
        return salons.salon(id, Languages.language(lang));
    }

    @GetMapping("/api/v1/public/salons/{id}/reviews")
    @Routed(Routed.By.SALON)
    @PreAuthorize("permitAll()")
    ReviewPage reviews(
            @PathVariable UUID id,
            @RequestParam(defaultValue = Languages.DEFAULT) String lang,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        return salons.reviews(id, Languages.language(lang), page, size);
    }
}
