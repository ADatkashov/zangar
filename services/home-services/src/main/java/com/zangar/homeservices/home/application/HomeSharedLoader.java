package com.zangar.homeservices.home.application;

import com.zangar.homeservices.home.application.HomeRows.*;
import com.zangar.homeservices.home.application.HomeViews.*;
import com.zangar.homeservices.home.domain.HomeSectionKey;
import com.zangar.homeservices.home.infrastructure.HomeContentRepository;
import com.zangar.homeservices.home.infrastructure.HomeMasterRepository;
import com.zangar.homeservices.web.ApiException;
import java.util.List;
import java.util.function.IntFunction;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;

/** Builds (and caches) what everyone in one city sees. A block that is off is not even queried. */
@Component
class HomeSharedLoader {
    private final HomeContentRepository content;
    private final HomeMasterRepository masters;
    private final HomeCache cache;

    HomeSharedLoader(HomeContentRepository content, HomeMasterRepository masters, HomeCache cache) {
        this.content = content;
        this.masters = masters;
        this.cache = cache;
    }

    Shared shared(String city, String l) {
        return cache.get(city + "/" + l, () -> load(city, l));
    }

    private Shared load(String slug, String l) {
        City city = content.city(slug, l)
                .orElseThrow(() -> new ApiException(HttpStatus.SERVICE_UNAVAILABLE, "city_not_configured", "The default city is not configured"));
        Layout layout = content.layout(slug);
        String seasonal = HomeSectionKey.SEASONAL.code();
        String recommended = HomeSectionKey.RECOMMENDED.code();
        List<Section> sections = layout.sections().stream()
                .map(s -> s.key().equals(seasonal) || s.key().equals(recommended)
                        ? new Section(s.key(), s.limit(), content.collectionTitle(s.key(), slug, l)) : s)
                .toList();
        return new Shared(city, sections,
                block(layout, HomeSectionKey.BANNERS, n -> content.banners(slug, l, n)),
                block(layout, HomeSectionKey.CATEGORIES, n -> content.categories(slug, l, n)),
                block(layout, HomeSectionKey.POPULAR, n -> content.popular(slug, l, n, 0)),
                block(layout, HomeSectionKey.MASTERS, n -> masters.masters(slug, l, n)),
                block(layout, HomeSectionKey.SEASONAL, n -> content.curated(seasonal, slug, l, n, 0)),
                block(layout, HomeSectionKey.OFFERS, n -> content.offers(slug, l, n)),
                block(layout, HomeSectionKey.RECOMMENDED, n -> content.curated(recommended, slug, l, n, 0)),
                block(layout, HomeSectionKey.NEW, n -> content.newServices(slug, l, n, 0)));
    }

    private static <T> List<T> block(Layout layout, HomeSectionKey key, IntFunction<List<T>> query) {
        Integer limit = layout.limits().get(key.code());
        return limit == null ? List.of() : query.apply(limit);
    }
}
