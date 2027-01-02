package com.zangar.homeservices.home.application;

import com.zangar.homeservices.catalog.application.ViewerCity;
import com.zangar.homeservices.catalog.domain.CatalogLanguage;
import com.zangar.homeservices.home.application.HomeRows.*;
import com.zangar.homeservices.home.application.HomeViews.*;
import com.zangar.homeservices.home.domain.HomeRules;
import com.zangar.homeservices.home.domain.HomeSectionKey;
import com.zangar.homeservices.home.infrastructure.HomeContentRepository;
import com.zangar.homeservices.home.infrastructure.HomeMasterRepository;
import com.zangar.homeservices.home.infrastructure.HomeViewerRepository;
import com.zangar.homeservices.shared.WireTime;
import com.zangar.homeservices.web.ApiException;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * The customer Home screen and the lists behind it. {@code me} is empty for a guest: no unread count, favourites, repeat orders or
 * server-side history; a guest's recently viewed services travel with the request instead.
 */
@Service
public class HomeService {
    private final HomeSharedLoader loader;
    private final HomeContentRepository content;
    private final HomeMasterRepository masters;
    private final HomeViewerRepository viewer;
    private final ViewerCity viewerCity;
    private final HomeCards cards;

    HomeService(HomeSharedLoader loader, HomeContentRepository content, HomeMasterRepository masters, HomeViewerRepository viewer,
                ViewerCity viewerCity, HomeCards cards) {
        this.loader = loader;
        this.content = content;
        this.masters = masters;
        this.viewer = viewer;
        this.viewerCity = viewerCity;
        this.cards = cards;
    }

    public HomeView home(String me, String lang, String cityParam, List<UUID> recentIds) {
        String l = CatalogLanguage.of(lang);
        String slug = city(me, cityParam);
        Shared shared = loader.shared(slug, l);
        Map<String, Integer> limits = shared.sections().stream().collect(Collectors.toMap(Section::key, Section::limit));
        Set<UUID> favorites = me.isEmpty() ? Set.of() : viewer.favorites(me);
        Integer recentLimit = limits.get(HomeSectionKey.RECENT.code());
        Integer repeatLimit = limits.get(HomeSectionKey.REPEAT.code());
        List<Card> recent = recentLimit == null ? List.of() : cards.cards(recent(me, slug, l, recentIds, recentLimit, 0), favorites);
        List<Repeat> repeat = repeatLimit == null || me.isEmpty() ? List.of() : viewer.repeat(me, slug, l, repeatLimit).stream()
                .map(r -> new Repeat(r.orderId(), r.serviceId(), r.title(), WireTime.iso(r.orderedAt()), r.categoryIcon())).toList();
        return new HomeView(shared.city(), me.isEmpty() ? 0 : viewer.unread(me), shared.sections(),
                shared.banners().stream().map(cards::banner).toList(), shared.categories(), cards.cards(shared.popular(), favorites),
                masters(me, slug, l, shared.masters(), limits.get(HomeSectionKey.MASTERS.code())), cards.cards(shared.seasonal(), favorites),
                shared.offers().stream().map(cards::offer).toList(), cards.cards(shared.recommended(), favorites), recent, repeat,
                cards.cards(shared.newServices(), favorites));
    }

    /** "All" of one service block, page by page. A block Control switched off has nothing to list. */
    public SectionPage section(String me, String key, String lang, String cityParam, List<UUID> recentIds, int page, int size) {
        String l = CatalogLanguage.of(lang);
        HomeSectionKey section = HomeSectionKey.of(key).orElse(null);
        if (page < 0 || page > 500 || size < 1 || size > HomeRules.MAX_LIMIT) throw invalid("Invalid page");
        String slug = city(me, cityParam);
        Shared shared = loader.shared(slug, l);
        Section configured = shared.sections().stream().filter(s -> s.key().equals(key)).findFirst().orElse(null);
        long offset = (long) page * size;
        int more = size + 1;
        List<CardRow> rows = section == null ? null : switch (section) {
            case POPULAR -> configured == null ? List.of() : content.popular(slug, l, more, offset);
            case NEW -> configured == null ? List.of() : content.newServices(slug, l, more, offset);
            case SEASONAL, RECOMMENDED -> configured == null ? List.of() : content.curated(key, slug, l, more, offset);
            case RECENT -> configured == null ? List.of() : recent(me, slug, l, recentIds, more, offset);
            case BANNERS, CATEGORIES, MASTERS, OFFERS, REPEAT -> null;
        };
        if (rows == null) throw new ApiException(HttpStatus.NOT_FOUND, "section_not_found", "Section not found");
        Set<UUID> favorites = me.isEmpty() ? Set.of() : viewer.favorites(me);
        List<CardRow> shown = rows.subList(0, Math.min(size, rows.size()));
        return new SectionPage(key, configured == null ? null : configured.title(), cards.cards(shown, favorites), page, rows.size() > size);
    }

    public MasterProfile master(String me, UUID id, String lang, String cityParam) {
        String l = CatalogLanguage.of(lang);
        String slug = city(me, cityParam);
        MasterRow m = masters.master(id, slug, l)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "master_not_found", "Master not found"));
        Set<UUID> favorites = me.isEmpty() ? Set.of() : viewer.favorites(me);
        return new MasterProfile(cards.master(m, !me.isEmpty() && viewer.favoriteMasters(me).contains(id)), m.experienceYears(), m.partnerName(),
                cards.cards(masters.services(m.id(), m.partnerId(), slug, l), favorites));
    }

    /**
     * The customer's marked masters, newest mark first, narrowed like a master's profile: the city, and only masters
     * who can be booked there. One who cannot stays marked and is left out.
     */
    public List<Master> favoriteMasters(String me, String lang, String cityParam) {
        String l = CatalogLanguage.of(lang);
        List<UUID> order = viewer.markedMastersNewestFirst(me);
        Map<UUID, MasterRow> found = masters.marked(new java.util.HashSet<>(order), city(me, cityParam), l, Math.max(1, order.size()))
                .stream().collect(Collectors.toMap(MasterRow::id, m -> m));
        return order.stream().filter(found::containsKey).map(id -> cards.master(found.get(id), true)).toList();
    }

    @Transactional
    public void viewed(String me, UUID serviceId) {
        if (!viewer.serviceVisible(serviceId)) throw new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found");
        viewer.recordView(me, serviceId);
    }

    @Transactional
    public void favoriteMaster(String me, UUID id, boolean favorite) {
        if (favorite && !viewer.masterExists(id)) throw new ApiException(HttpStatus.NOT_FOUND, "master_not_found", "Master not found");
        viewer.favoriteMaster(me, id, favorite);
    }

    /** The customer's marked masters lead the block; the city's best rated fill the rest. */
    private List<Master> masters(String me, String slug, String l, List<MasterRow> shared, Integer limit) {
        if (limit == null) return List.of();
        Set<UUID> marked = me.isEmpty() ? Set.of() : viewer.favoriteMasters(me);
        List<Master> out = new ArrayList<>();
        masters.marked(marked, slug, l, limit).forEach(m -> out.add(cards.master(m, true)));
        shared.stream().filter(m -> !marked.contains(m.id())).forEach(m -> out.add(cards.master(m, false)));
        return out.subList(0, Math.min(limit, out.size()));
    }

    private List<CardRow> recent(String me, String slug, String l, List<UUID> ids, int limit, long offset) {
        if (!me.isEmpty()) return viewer.recent(me, slug, l, limit, offset);
        if (ids == null || ids.isEmpty()) return List.of();
        if (ids.size() > HomeRules.VIEW_HISTORY) throw invalid("Too many recently viewed services");
        List<UUID> wanted = ids.stream().filter(Objects::nonNull).distinct().toList();
        Map<UUID, CardRow> found = viewer.byIds(wanted, slug, l).stream().collect(Collectors.toMap(CardRow::id, r -> r));
        List<CardRow> ordered = new ArrayList<>();
        for (UUID id : wanted) if (found.containsKey(id)) ordered.add(found.get(id));
        return ordered.stream().skip(offset).limit(limit).toList();
    }

    private String city(String me, String cityParam) {
        if (cityParam == null) return viewerCity.slug(me);
        if (!cityParam.matches("[a-z][a-z-]{1,39}")) throw invalid("Invalid city");
        if (!content.cityActive(cityParam)) throw new ApiException(HttpStatus.NOT_FOUND, "city_not_found", "City not found");
        return cityParam;
    }

    private static ApiException invalid(String message) {
        return new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", message);
    }
}
