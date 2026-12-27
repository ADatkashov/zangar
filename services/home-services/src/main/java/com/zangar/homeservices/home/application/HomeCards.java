package com.zangar.homeservices.home.application;

import com.zangar.homeservices.catalog.application.CatalogImages;
import com.zangar.homeservices.home.application.HomeRows.*;
import com.zangar.homeservices.home.application.HomeViews.*;
import com.zangar.homeservices.specialists.domain.PublicName;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.springframework.stereotype.Component;

/** Turns cached rows into what one caller receives: fresh image links and their own favourite flags. */
@Component
class HomeCards {
    private final CatalogImages images;

    HomeCards(CatalogImages images) {
        this.images = images;
    }

    List<Card> cards(List<CardRow> rows, Set<UUID> favorites) {
        return rows.stream().map(r -> new Card(r.id(), r.title(), r.price(), r.priceType(), r.currency(), images.url(r.imageKey()),
                favorites.contains(r.id()), r.price() == r.basePrice() ? null : r.basePrice())).toList();
    }

    Master master(MasterRow r, boolean favorite) {
        return new Master(r.id(), PublicName.of(r.name()), images.url(r.photoKey()), r.specialty(), r.verified(), r.rating(), r.reviews(), favorite);
    }

    Banner banner(BannerRow r) {
        return new Banner(r.id(), r.title(), r.subtitle(), r.cta(), images.url(r.imageKey()), r.action(), r.campaignId());
    }

    Offer offer(OfferRow r) {
        return new Offer(r.id(), r.serviceId(), r.serviceTitle(), r.percent(), r.subtitle(), r.price(), r.basePrice(), r.currency(),
                images.url(r.imageKey()), com.zangar.homeservices.shared.WireTime.iso(r.endsAt()));
    }
}
