package com.zangar.beauty.salon.application;

import com.zangar.beauty.appointment.application.SalonAvailabilityService;
import com.zangar.beauty.salon.domain.PublicReview;
import com.zangar.beauty.salon.domain.ReviewPage;
import com.zangar.beauty.salon.domain.SalonCard;
import com.zangar.beauty.salon.domain.SalonDetail;
import com.zangar.beauty.salon.domain.SalonMatch;
import com.zangar.beauty.salon.domain.SalonPage;
import com.zangar.beauty.salon.domain.SalonSearch;
import com.zangar.beauty.salon.infrastructure.SalonDetailRepository;
import com.zangar.beauty.salon.infrastructure.SalonRepository;
import com.zangar.beauty.web.ApiException;
import java.time.ZoneId;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Public salon reads; they need no account and expose no consumer data. */
@Service
public class SalonQueryService {
    private static final int MAX_REVIEW_PAGE = 50;

    private final SalonRepository salons;
    private final SalonDetailRepository details;
    private final SalonAvailabilityService availability;

    SalonQueryService(SalonRepository salons, SalonDetailRepository details, SalonAvailabilityService availability) {
        this.salons = salons;
        this.details = details;
        this.availability = availability;
    }

    @Transactional(readOnly = true)
    public SalonPage search(SalonSearch search) {
        List<SalonMatch> matches = salons.search(search);
        if (search.availableToday()) {
            Set<UUID> open = availability.openToday(matches.stream().map(SalonMatch::day).toList());
            matches = matches.stream().filter(m -> open.contains(m.day().partnerId())).toList();
        }
        long from = (long) search.page() * search.size();
        List<SalonMatch> page = matches.stream().skip(from).limit(search.size()).toList();
        List<SalonCard> cards = salons.cards(page.stream().map(m -> m.day().partnerId()).toList());
        List<SalonCard> items = cards.stream()
                .map(card -> card.at(page.stream().filter(m -> m.day().partnerId().equals(card.id()))
                        .findFirst().map(SalonMatch::distanceMeters).orElse(null)))
                .toList();
        return new SalonPage(search.city(), matches.size(), items, matches.size() > from + page.size());
    }

    @Transactional(readOnly = true)
    public SalonDetail salon(UUID id, String language) {
        String timezone = details.timezone(id).orElseThrow(SalonQueryService::notFound);
        SalonCard card = salons.cards(List.of(id)).stream().findFirst().orElseThrow(SalonQueryService::notFound);
        return new SalonDetail(card, timezone, details.hours(id), details.gallery(id), details.services(id, language),
                details.masters(id));
    }

    @Transactional(readOnly = true)
    public ReviewPage reviews(UUID id, String language, int page, int size) {
        if (page < 0 || size < 1 || size > MAX_REVIEW_PAGE) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Invalid page parameters");
        }
        ZoneId zone = ZoneId.of(details.timezone(id).orElseThrow(SalonQueryService::notFound));
        SalonCard card = salons.cards(List.of(id)).stream().findFirst().orElseThrow(SalonQueryService::notFound);
        long offset = (long) page * size;
        List<PublicReview> items = details.reviews(id, language, zone, size, offset);
        return new ReviewPage(card.ratingAverage(), card.ratingCount(), items, card.ratingCount() > offset + items.size());
    }

    static ApiException notFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "salon_not_found", "Salon not found");
    }
}
