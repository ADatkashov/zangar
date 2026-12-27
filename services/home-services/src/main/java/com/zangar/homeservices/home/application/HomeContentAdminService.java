package com.zangar.homeservices.home.application;

import com.zangar.homeservices.catalog.application.StorefrontChanged;
import com.zangar.homeservices.home.application.HomeAdminViews.*;
import com.zangar.homeservices.home.infrastructure.HomeCollectionRepository;
import com.zangar.homeservices.home.infrastructure.HomeLayoutRepository;
import com.zangar.homeservices.home.infrastructure.HomeOfferRepository;
import com.zangar.homeservices.shared.ControlEventLog;
import com.zangar.homeservices.web.ApiException;
import java.util.List;
import java.util.UUID;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Curated collections (seasonal, recommended) and real time-limited price offers. */
@Service
public class HomeContentAdminService {
    private final HomeCollectionRepository collections;
    private final HomeOfferRepository offers;
    private final HomeLayoutRepository cities;
    private final ControlEventLog audit;
    private final ApplicationEventPublisher events;

    HomeContentAdminService(HomeCollectionRepository collections, HomeOfferRepository offers, HomeLayoutRepository cities,
                            ControlEventLog audit, ApplicationEventPublisher events) {
        this.collections = collections;
        this.offers = offers;
        this.cities = cities;
        this.audit = audit;
        this.events = events;
    }

    @Transactional(readOnly = true)
    public List<CollectionView> collections() {
        return collections.list(null);
    }

    @Transactional
    public CollectionView createCollection(Jwt actor, CollectionInput in) {
        CollectionInput clean = check(in);
        UUID id = UUID.randomUUID();
        collections.insert(id, clean);
        collections.replaceServices(id, clean.serviceIds());
        changed(actor, "home.collection.create", id);
        return collections.list(id).getFirst();
    }

    @Transactional
    public CollectionView updateCollection(Jwt actor, UUID id, CollectionInput in) {
        CollectionInput clean = check(in);
        if (!collections.update(id, clean)) throw new ApiException(HttpStatus.NOT_FOUND, "collection_not_found", "Collection not found");
        collections.replaceServices(id, clean.serviceIds());
        changed(actor, "home.collection.update", id);
        return collections.list(id).getFirst();
    }

    private CollectionInput check(CollectionInput in) {
        String[] t = HomeAdminRules.texts(in.titleRu(), in.titleKk(), in.titleEn());
        HomeAdminRules.window(in.startsAt(), in.endsAt());
        if (in.city() != null && !cities.cityExists(in.city())) throw new ApiException(HttpStatus.NOT_FOUND, "city_not_found", "City not found");
        List<UUID> ids = in.serviceIds().stream().distinct().toList();
        List<String> found = collections.serviceCities(ids);
        if (found.size() != ids.size()) throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "service_not_found", "Service not found");
        if (in.city() != null && found.stream().anyMatch(c -> !c.equals(in.city()))) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "service_city_mismatch", "A service is sold in another city");
        }
        return new CollectionInput(in.section(), in.city(), t[0], t[1], t[2], in.active() == null || in.active(), in.startsAt(),
                in.endsAt(), in.sortOrder() == null ? 100 : in.sortOrder(), ids);
    }

    @Transactional(readOnly = true)
    public List<OfferView> offers() {
        return offers.list(null);
    }

    @Transactional
    public OfferView createOffer(Jwt actor, OfferInput in) {
        UUID id = UUID.randomUUID();
        OfferInput clean = check(id, in);
        offers.insert(id, clean, actor.getSubject());
        changed(actor, "home.offer.create", id);
        return offers.list(id).getFirst();
    }

    @Transactional
    public OfferView updateOffer(Jwt actor, UUID id, OfferInput in) {
        if (offers.list(id).isEmpty()) throw new ApiException(HttpStatus.NOT_FOUND, "offer_not_found", "Offer not found");
        OfferInput clean = check(id, in);
        offers.update(id, clean);
        changed(actor, "home.offer.update", id);
        return offers.list(id).getFirst();
    }

    private OfferInput check(UUID id, OfferInput in) {
        String[] t = HomeAdminRules.texts(in.subtitleRu(), in.subtitleKk(), in.subtitleEn());
        HomeAdminRules.window(in.startsAt(), in.endsAt());
        OfferInput clean = new OfferInput(in.serviceId(), in.percent(), t[0], t[1], t[2], in.active() == null || in.active(), in.startsAt(),
                in.endsAt(), in.sortOrder() == null ? 100 : in.sortOrder(), in.partnerAgreement().strip());
        String priceType = offers.lockPriceType(in.serviceId())
                .orElseThrow(() -> new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "service_not_found", "Service not found"));
        // An offer being switched off stays editable even after the service stopped having a fixed price.
        if (clean.active() && !"fixed".equals(priceType)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "discount_requires_fixed_price", "Only a fixed price can be discounted");
        }
        if (clean.active() && offers.overlaps(id, clean)) {
            throw new ApiException(HttpStatus.CONFLICT, "offer_overlap", "The service already has an offer in this period");
        }
        return clean;
    }

    private void changed(Jwt actor, String action, Object resource) {
        audit.record(actor, action, resource);
        events.publishEvent(new StorefrontChanged());
    }
}
