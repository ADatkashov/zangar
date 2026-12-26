package com.zangar.homeservices.catalog.application;

import com.zangar.homeservices.catalog.application.DetailsViews.*;
import com.zangar.homeservices.catalog.domain.CatalogLanguage;
import com.zangar.homeservices.catalog.infrastructure.ServiceDetailsRepository.Offer;
import com.zangar.homeservices.catalog.infrastructure.ServiceDetailsRepository;
import com.zangar.homeservices.web.ApiException;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** One aggregated, localised read of a service. Everything shown is stored data; a missing part is null/empty. */
@Service
public class ServiceDetailsService {
    private final ServiceDetailsRepository repo;
    private final ViewerCity viewerCity;
    private final CatalogImages images;

    ServiceDetailsService(ServiceDetailsRepository repo, ViewerCity viewerCity, CatalogImages images) {
        this.repo = repo;
        this.viewerCity = viewerCity;
        this.images = images;
    }

    @Transactional(readOnly = true)
    public Details details(String me, UUID id, String city, String lang) {
        String l = CatalogLanguage.of(lang);
        if (city != null && !city.matches("[a-z][a-z-]{1,39}")) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Invalid city");
        }
        String selected = city == null ? viewerCity.slug(me) : city;
        City selectedCity = repo.activeCity(selected, l)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "city_not_found", "City not found"));
        Offer o = repo.offer(id, me, l).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found"));

        // Gallery: available images in display order; the legacy single cover stands in only while the service has no gallery rows.
        List<GalleryImage> gallery = repo.gallery(id).stream().map(r -> image(r.id(), r.key(), r.revision(), r.order())).toList();
        if (gallery.isEmpty() && o.imageKey() != null) {
            String key = o.imageKey();
            gallery = List.of(image(UUID.nameUUIDFromBytes(key.getBytes(java.nio.charset.StandardCharsets.UTF_8)), key, key.substring(key.lastIndexOf('/') + 1), 0));
        }
        final List<GalleryImage> ordered = gallery;
        gallery = java.util.stream.IntStream.range(0, ordered.size()).mapToObj(i -> {
            GalleryImage g = ordered.get(i);
            return new GalleryImage(g.id(), g.url(), g.revision(), i, i == 0, g.available());
        }).toList();

        List<Work> included = repo.works(id, l);
        // The legacy free-text list stands in only for offers whose works were never managed: an explicit empty replacement stays empty.
        if (included.isEmpty() && o.included() != null && !o.included().isBlank()
                && !repo.contentManaged(id)) {
            String[] lines = o.included().split("\\R");
            java.util.ArrayList<Work> legacy = new java.util.ArrayList<>();
            for (String line : lines) {
                if (!line.isBlank()) legacy.add(new Work(UUID.nameUUIDFromBytes((id + "#" + legacy.size()).getBytes(java.nio.charset.StandardCharsets.UTF_8)), line.strip(), legacy.size()));
            }
            included = legacy;
        }

        boolean numeric = o.priceType().equals("fixed") || o.priceType().equals("from");
        Price price = new Price(o.priceType(), numeric ? o.price() : null, o.currency());
        java.util.ArrayList<Benefit> benefits = new java.util.ArrayList<>();
        if (o.warranty() != null) benefits.add(new Benefit("warranty", o.warranty()));
        benefits.add(new Benefit("flexible_time", null));   // every service is booked by picking a slot
        if (numeric) benefits.add(new Benefit("transparent_price", null));

        boolean here = o.city().equals(selectedCity.slug());
        Order order = here ? new Order(true, null) : new Order(false, "other_city");
        return new Details(o.id(), o.title(), o.description(), o.categoryId() == null ? null : new CategoryRef(o.categoryId(), o.categoryTitle()),
                selectedCity, gallery, o.rating(), o.reviews(), price, List.copyOf(benefits), included, here ? repo.master(id, o.partnerId(), l, images::url) : null,
                o.favorite(), order);
    }

    private GalleryImage image(UUID id, String key, String revision, int order) {
        String url = images.url(key);
        return new GalleryImage(id, url, revision, order, order == 0, url != null);
    }
}
