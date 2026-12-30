package com.zangar.beauty.catalog.api.shared;

import com.zangar.beauty.shared.Routed;
import static com.zangar.beauty.security.PlatformRoles.ANY_ROLE;

import com.zangar.beauty.catalog.application.CatalogQueryService;
import com.zangar.beauty.catalog.domain.CategoryView;
import com.zangar.beauty.catalog.domain.Languages;
import com.zangar.beauty.catalog.domain.ServicePage;
import com.zangar.beauty.catalog.domain.ServiceView;
import java.util.List;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.*;

@RestController
public class CatalogController {
    private final CatalogQueryService catalog;

    public CatalogController(CatalogQueryService catalog) {
        this.catalog = catalog;
    }

    @GetMapping("/api/v1/catalog/categories")
    @Routed(Routed.By.PRIMARY)
    @PreAuthorize(ANY_ROLE)
    List<CategoryView> categories(@RequestParam(defaultValue = Languages.DEFAULT) String lang) {
        return catalog.categories(lang);
    }

    @GetMapping("/api/v1/catalog/services")
    @Routed(Routed.By.CITY)
    @PreAuthorize(ANY_ROLE)
    ServicePage services(
            @RequestParam(required = false) String city,
            @RequestParam(defaultValue = Languages.DEFAULT) String lang,
            @RequestParam(defaultValue = "") String query,
            @RequestParam(required = false) UUID categoryId,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        return catalog.services(city, lang, query, categoryId, page, size);
    }

    @GetMapping("/api/v1/catalog/services/{id}")
    @Routed(Routed.By.SERVICE)
    @PreAuthorize(ANY_ROLE)
    ServiceView service(@PathVariable UUID id, @RequestParam(defaultValue = Languages.DEFAULT) String lang) {
        return catalog.service(id, lang);
    }
}
