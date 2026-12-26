import 'package:flutter/foundation.dart';
import 'package:zangar_design/zangar_design.dart' show CityTime;

import '../search/search_models.dart' show CatalogMaster;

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

/// A server image URL carries a short-lived signature; its path alone identifies the picture, so the image cache keys on it.
String? imageCacheKeyOf(String? url) {
  if (url == null) return null;
  final u = Uri.tryParse(url);
  return u == null ? url : '${u.host}${u.path}';
}

/// One service card of any block.
@immutable
class HomeCard {
  const HomeCard({required this.id, required this.title, required this.priceFromTenge, required this.favorite, this.imageUrl, this.priceType = 'from', this.originalPriceTenge});
  final String id;
  final String title;
  final int priceFromTenge;
  final bool favorite;
  final String? imageUrl;

  /// How the price is read: `fixed`, `from`, `negotiable` or `after_diagnostics` (the same rule as on the service details screen).
  final String priceType;

  /// The price before a running special offer lowered [priceFromTenge]; null when no offer applies.
  final int? originalPriceTenge;

  HomeCard withFavorite(bool value) => HomeCard(id: id, title: title, priceFromTenge: priceFromTenge, favorite: value, imageUrl: imageUrl, priceType: priceType, originalPriceTenge: originalPriceTenge);

  String? get imageCacheKey => imageCacheKeyOf(imageUrl);

  static HomeCard fromJson(Map<String, dynamic> j) => HomeCard(
        id: j['id'] as String,
        title: j['title'] as String,
        priceFromTenge: (j['priceFrom'] as num).toInt(),
        favorite: j['favorite'] as bool,
        imageUrl: j['imageUrl'] as String?,
        priceType: (j['priceType'] as String?) ?? 'from',
        originalPriceTenge: (j['originalPrice'] as num?)?.toInt(),
      );
}

typedef PopularService = HomeCard;

/// A master card of the Home screen: the public master data plus whether this customer marked them.
@immutable
class HomeMaster {
  const HomeMaster({required this.master, this.favorite = false});
  final CatalogMaster master;
  final bool favorite;

  HomeMaster withFavorite(bool value) => HomeMaster(master: master, favorite: value);

  static HomeMaster fromJson(Map<String, dynamic> j) => HomeMaster(master: CatalogMaster.fromJson(j), favorite: (j['favorite'] as bool?) ?? false);
}

/// A running price cut on one service.
@immutable
class HomeOffer {
  const HomeOffer({required this.id, required this.serviceId, required this.serviceTitle, required this.percent, this.subtitle, required this.priceFromTenge, required this.originalPriceTenge, this.imageUrl});
  final String id;
  final String serviceId;
  final String serviceTitle;
  final int percent;
  final String? subtitle;
  final int priceFromTenge;
  final int originalPriceTenge;
  final String? imageUrl;

  static HomeOffer fromJson(Map<String, dynamic> j) => HomeOffer(
        id: j['id'] as String,
        serviceId: j['serviceId'] as String,
        serviceTitle: j['serviceTitle'] as String,
        percent: (j['percent'] as num).toInt(),
        subtitle: j['subtitle'] as String?,
        priceFromTenge: (j['priceFrom'] as num).toInt(),
        originalPriceTenge: (j['originalPrice'] as num).toInt(),
        imageUrl: j['imageUrl'] as String?,
      );
}

/// A completed order the customer can place again.
@immutable
class HomeRepeat {
  const HomeRepeat({required this.orderId, required this.serviceId, required this.title, required this.orderedAt, this.categoryIcon});
  final String orderId;
  final String serviceId;
  final String title;
  final DateTime orderedAt;
  final String? categoryIcon;

  static HomeRepeat fromJson(Map<String, dynamic> j) => HomeRepeat(
        orderId: j['orderId'] as String,
        serviceId: j['serviceId'] as String,
        title: j['title'] as String,
        orderedAt: CityTime.parse(j['orderedAt'] as String),
        categoryIcon: j['categoryIcon'] as String?,
      );
}

/// One block to show, in the order Control set.
@immutable
class HomeSection {
  const HomeSection(this.key, {this.limit = 8, this.title});
  final String key;
  final int limit;

  /// A curated name that replaces the app's own heading.
  final String? title;

  static const defaultOrder = ['banners', 'categories', 'popular', 'masters', 'seasonal', 'offers', 'recommended', 'recent', 'repeat', 'new'];
}

/// The blocks that list service cards and can be opened in full ("All").
const serviceBlocks = {'popular', 'new', 'seasonal', 'recommended', 'recent'};

/// One page of a block opened in full.
@immutable
class HomeSectionPage {
  const HomeSectionPage({required this.items, required this.hasMore, this.title});
  final List<HomeCard> items;
  final bool hasMore;
  final String? title;

  static HomeSectionPage fromJson(Map<String, dynamic> j) => HomeSectionPage(
        items: _list(j['items'], HomeCard.fromJson),
        hasMore: j['hasMore'] as bool,
        title: j['title'] as String?,
      );
}

/// A master with the services they perform.
@immutable
class HomeMasterProfile {
  const HomeMasterProfile({required this.master, this.experienceYears, this.partnerName, required this.services});
  final HomeMaster master;
  final int? experienceYears;
  final String? partnerName;
  final List<HomeCard> services;

  static HomeMasterProfile fromJson(Map<String, dynamic> j) => HomeMasterProfile(
        master: HomeMaster.fromJson(j['master'] as Map<String, dynamic>),
        experienceYears: (j['experienceYears'] as num?)?.toInt(),
        partnerName: j['partnerName'] as String?,
        services: _list(j['services'], HomeCard.fromJson),
      );
}

List<T> _list<T>(Object? raw, T Function(Map<String, dynamic>) from) => [for (final e in ((raw as List<dynamic>?) ?? const []).cast<Map<String, dynamic>>()) from(e)];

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
          : _list(j['sections'], (s) => HomeSection(s['key'] as String, limit: (s['limit'] as num).toInt(), title: s['title'] as String?)),
      banners: _list(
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
      categories: _list(j['categories'], (k) => HomeCategory(id: k['id'] as String, title: k['title'] as String, icon: k['icon'] as String?)),
      popular: _list(j['popular'], HomeCard.fromJson),
      masters: _list(j['masters'], HomeMaster.fromJson),
      seasonal: _list(j['seasonal'], HomeCard.fromJson),
      offers: _list(j['specialOffers'], HomeOffer.fromJson),
      recommended: _list(j['recommended'], HomeCard.fromJson),
      recent: _list(j['recentlyViewed'], HomeCard.fromJson),
      repeats: _list(j['repeatOrders'], HomeRepeat.fromJson),
      newServices: _list(j['newServices'], HomeCard.fromJson),
    );
  }
}
