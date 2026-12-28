package com.zangar.beauty.salon.application;

import com.zangar.beauty.salon.domain.SalonCard;
import com.zangar.beauty.salon.infrastructure.FavoriteSalonRepository;
import com.zangar.beauty.salon.infrastructure.SalonDetailRepository;
import com.zangar.beauty.salon.infrastructure.SalonRepository;
import java.util.List;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** A consumer's own favorite salons; adding and removing are idempotent. */
@Service
public class FavoriteSalonService {
    private final FavoriteSalonRepository favorites;
    private final SalonRepository salons;
    private final SalonDetailRepository details;

    FavoriteSalonService(FavoriteSalonRepository favorites, SalonRepository salons, SalonDetailRepository details) {
        this.favorites = favorites;
        this.salons = salons;
        this.details = details;
    }

    @Transactional
    public void add(String consumer, UUID partnerId) {
        if (details.timezone(partnerId).isEmpty()) throw SalonQueryService.notFound();
        favorites.add(consumer, partnerId);
    }

    @Transactional
    public void remove(String consumer, UUID partnerId) {
        favorites.remove(consumer, partnerId);
    }

    @Transactional(readOnly = true)
    public List<SalonCard> list(String consumer) {
        return salons.cards(favorites.list(consumer));
    }
}
