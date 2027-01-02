import 'package:flutter/foundation.dart';

import 'card_models.dart';

export 'card_models.dart';

/// What the Home screen shows, exactly as `GET /api/v1/me/home` returns it (see services/home-services/api/openapi.yaml).
@immutable
class HomeCity {
  const HomeCity({required this.slug, required this.name});
  final String slug;
  final String name;
}

/// Where a banner button leads. `catalog` opens the whole catalog; `category` / `service` carry the target id.
@immutable
class BannerAction {
  const BannerAction({required this.type, this.target});
  final String type;
  final String? target;
}

@immutable
class HomeBanner {
  const HomeBanner({required this.id, required this.title, required this.subtitle, required this.cta, required this.action, this.imageUrl});
  final String id;
  final String title;
  final String subtitle;
  final String cta;
  final BannerAction action;

  /// Short-lived read URL of the image in object storage; null when the banner has no stored image (the drawn artwork is shown).
  final String? imageUrl;
}

@immutable
class HomeCategory {
  const HomeCategory({required this.id, required this.title, this.icon});
  final String id;
  final String title;
  final String? icon;
}

/// One block to show, in the order Control set.
@immutable
class HomeSection {
  const HomeSection(this.key, {this.limit = 8, this.title});
  final String key;
  final int limit;

  /// A curated name that replaces the app's own heading.
  final String? title;

  /// The order of the V3.1 frames (127:102912, 127:102892); blocks they do not draw follow.
  static const defaultOrder = ['banners', 'categories', 'popular', 'repeat', 'offers', 'masters', 'seasonal', 'recommended', 'recent', 'new'];
}

/// The blocks that list service cards and can be opened in full ("All").
const serviceBlocks = {'popular', 'new', 'seasonal', 'recommended', 'recent'};

@immutable
class HomeData {
  const HomeData({
    required this.city,
    required this.unread,
    this.banners = const [],
    this.categories = const [],
    this.popular = const [],
    this.masters = const [],
    this.seasonal = const [],
    this.offers = const [],
    this.recommended = const [],
    this.recent = const [],
    this.repeats = const [],
    this.newServices = const [],
    this._sections,
  });

  final HomeCity city;
  final int unread;
  final List<HomeBanner> banners;
  final List<HomeCategory> categories;
  final List<HomeCard> popular;
  final List<HomeMaster> masters;
  final List<HomeCard> seasonal;
  final List<HomeOffer> offers;
  final List<HomeCard> recommended;
  final List<HomeCard> recent;
  final List<HomeRepeat> repeats;
  final List<HomeCard> newServices;
  final List<HomeSection>? _sections;

  /// The blocks in display order. A server that names none is shown in the reference order.
  List<HomeSection> get sections => _sections ?? [for (final k in HomeSection.defaultOrder) HomeSection(k)];

  List<HomeCard> cardsOf(String key) => switch (key) {
        'popular' => popular,
        'seasonal' => seasonal,
        'recommended' => recommended,
        'recent' => recent,
        'new' => newServices,
        _ => const [],
      };

  /// What the screen shows as the favourite state of a service; null when it is on no card.
  bool? favoriteOf(String serviceId) => [popular, seasonal, recommended, recent, newServices].expand((l) => l).where((c) => c.id == serviceId).firstOrNull?.favorite;

  /// Applies [value] (by service id) to every card list.
  HomeData withFavorites(Map<String, bool> value) {
    List<HomeCard> apply(List<HomeCard> list) => [for (final c in list) value.containsKey(c.id) ? c.withFavorite(value[c.id]!) : c];
    return copyWith(popular: apply(popular), seasonal: apply(seasonal), recommended: apply(recommended), recent: apply(recent), newServices: apply(newServices));
  }

  HomeData withMasterFavorite(String masterId, bool value) => copyWith(masters: [for (final m in masters) m.master.id == masterId ? m.withFavorite(value) : m]);

  HomeData copyWith({List<HomeCard>? popular, List<HomeCard>? seasonal, List<HomeCard>? recommended, List<HomeCard>? recent, List<HomeCard>? newServices, List<HomeMaster>? masters}) => HomeData(
        city: city,
        unread: unread,
        banners: banners,
        categories: categories,
        popular: popular ?? this.popular,
        masters: masters ?? this.masters,
        seasonal: seasonal ?? this.seasonal,
        offers: offers,
        recommended: recommended ?? this.recommended,
        recent: recent ?? this.recent,
        repeats: repeats,
        newServices: newServices ?? this.newServices,
        sections: _sections,
      );

  static HomeData fromJson(Map<String, dynamic> j) {
    final c = j['city'] as Map<String, dynamic>;
    return HomeData(
      city: HomeCity(slug: c['slug'] as String, name: c['name'] as String),
      unread: (j['unreadNotifications'] as num).toInt(),
      sections: j['sections'] == null
          ? null
          : cardList(j['sections'], (s) => HomeSection(s['key'] as String, limit: (s['limit'] as num).toInt(), title: s['title'] as String?)),
      banners: cardList(
        j['banners'],
        (b) => HomeBanner(
          id: b['id'] as String,
          title: b['title'] as String,
          subtitle: b['subtitle'] as String,
          cta: b['cta'] as String,
          imageUrl: b['imageUrl'] as String?,
          action: BannerAction(type: (b['action'] as Map<String, dynamic>)['type'] as String, target: (b['action'] as Map<String, dynamic>)['target'] as String?),
        ),
      ),
      categories: cardList(j['categories'], (k) => HomeCategory(id: k['id'] as String, title: k['title'] as String, icon: k['icon'] as String?)),
      popular: cardList(j['popular'], HomeCard.fromJson),
      masters: cardList(j['masters'], HomeMaster.fromJson),
      seasonal: cardList(j['seasonal'], HomeCard.fromJson),
      offers: cardList(j['specialOffers'], HomeOffer.fromJson),
      recommended: cardList(j['recommended'], HomeCard.fromJson),
      recent: cardList(j['recentlyViewed'], HomeCard.fromJson),
      repeats: cardList(j['repeatOrders'], HomeRepeat.fromJson),
      newServices: cardList(j['newServices'], HomeCard.fromJson),
    );
  }
}
